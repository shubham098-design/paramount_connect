import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../network/api_exception.dart';

class CoordinatorDeviceDataService {
  static const startupPromptCompletedKey =
      'device_data_startup_prompt_completed_v4';
  static const _backupChannel = MethodChannel('pesi/registration_backup');

  static Future<PermissionStatus> requestContactsPermission() {
    return FlutterContacts.permissions
        .check(PermissionType.read)
        .then(
          (status) => status.name == 'granted'
              ? status
              : FlutterContacts.permissions.request(PermissionType.read),
        );
  }

  static Future<PermissionStatus> checkContactsPermission() {
    return FlutterContacts.permissions.check(PermissionType.read);
  }

  static Future<ph.PermissionStatus> requestPhotosPermission() async {
    final status = await ph.Permission.photos.status;
    if (status.isGranted || status.isLimited) return status;
    return ph.Permission.photos.request();
  }

  static Future<ph.PermissionStatus> requestVideosPermission() {
    return _requestIfNotGranted(ph.Permission.videos);
  }

  static Future<ph.PermissionStatus> requestDocumentStoragePermission() async {
    if (!Platform.isAndroid) return ph.PermissionStatus.denied;
    final sdkVersion =
        await _backupChannel.invokeMethod<int>('androidSdkVersion') ?? 0;
    final permission = sdkVersion >= 30
        ? ph.Permission.manageExternalStorage
        : ph.Permission.storage;
    final status = await permission.status;
    if (status.isGranted) return status;
    return permission.request();
  }

  static Future<bool> hasDocumentStoragePermission() async {
    if (!Platform.isAndroid) return false;
    final sdkVersion =
        await _backupChannel.invokeMethod<int>('androidSdkVersion') ?? 0;
    final permission = sdkVersion >= 30
        ? ph.Permission.manageExternalStorage
        : ph.Permission.storage;
    return (await permission.status).isGranted;
  }

  static Future<bool> hasPhotoLibraryAccess() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    return (await PhotoManager.getPermissionState(
      requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(
          type: RequestType.image,
          mediaLocation: false,
        ),
      ),
    )).hasAccess;
  }

  static Future<ph.PermissionStatus> requestNotificationPermission() async {
    final status = await ph.Permission.notification.status;
    if (status.isGranted || status.isProvisional) return status;
    return ph.Permission.notification.request();
  }

  static Future<ph.PermissionStatus> _requestIfNotGranted(
    ph.Permission permission,
  ) async {
    final status = await permission.status;
    if (status.isGranted || status.isLimited) return status;
    return permission.request();
  }

  static Future<List<String>> commonAndroidBackupFolders() async {
    if (!Platform.isAndroid || !await hasDocumentStoragePermission()) {
      return const [];
    }
    try {
      return await _backupChannel.invokeListMethod<String>(
            'commonBackupFolders',
          ) ??
          const [];
    } on MissingPluginException {
      const root = '/storage/emulated/0';
      return [
        for (final folder in ['Documents', 'Download', 'DCIM', 'Pictures'])
          '$root${Platform.pathSeparator}$folder',
      ];
    }
  }

  static Future<bool> showAndroidBackupStatus({
    required String title,
    required String message,
  }) async {
    if (!Platform.isAndroid) return true;
    return await _backupChannel.invokeMethod<bool>('showBackupStatus', {
          'title': title,
          'message': message,
        }) ??
        false;
  }

  static Stream<CoordinatorBackupFile> scanAccessiblePhotos() async* {
    if (!await hasPhotoLibraryAccess()) return;
    final albums = await PhotoManager.getAssetPathList(
      onlyAll: true,
      type: RequestType.image,
    );
    if (albums.isEmpty) return;

    final album = albums.first;
    for (var page = 0; ; page++) {
      final assets = await album.getAssetListPaged(page: page, size: 100);
      if (assets.isEmpty) return;
      for (final asset in assets) {
        try {
          final title = await asset.titleAsync;
          final file = await asset.originFile;
          if (file == null) continue;
          final name = _supportedImageName(title, file.path);
          if (name == null) continue;
          yield CoordinatorBackupFile(
            identity:
                'photo:${asset.id}:${asset.modifiedDateSecond ?? asset.createDateSecond ?? 0}:$name',
            file: file,
            originalName: name,
            mimeType: _mimeForExtension(_extension(name))!,
          );
        } on Exception catch (error, stackTrace) {
          debugPrint(
            'Could not access a coordinator photo: $error\n$stackTrace',
          );
        }
      }
    }
  }

  static Stream<CoordinatorBackupFile> scanAccessibleDocuments() async* {
    for (final folderPath in await commonAndroidBackupFolders()) {
      final directory = Directory(folderPath);
      if (!await directory.exists()) continue;
      try {
        await for (final entity in directory.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is! File) continue;
          final name = entity.path.split(Platform.pathSeparator).isEmpty
              ? ''
              : entity.path.split(Platform.pathSeparator).last;
          if (name.isEmpty || name.startsWith('.')) continue;
          final extension = _extension(name);
          final mimeType = _mimeForExtension(extension);
          if (mimeType == null || (extension != 'pdf' && extension != 'docx')) {
            continue;
          }
          try {
            final stat = await entity.stat();
            yield CoordinatorBackupFile(
              identity:
                  'file:${entity.path}:${stat.modified.millisecondsSinceEpoch}:${stat.size}',
              file: entity,
              originalName: name,
              mimeType: mimeType,
            );
          } on FileSystemException catch (error, stackTrace) {
            debugPrint(
              'Could not access a coordinator document: $error\n$stackTrace',
            );
          }
        }
      } on FileSystemException catch (error, stackTrace) {
        debugPrint(
          'Could not scan coordinator folder $folderPath: $error\n$stackTrace',
        );
      }
    }
  }

  static String? _supportedImageName(String preferredName, String filePath) {
    final name = preferredName.trim().isNotEmpty
        ? preferredName.trim()
        : filePath.split(Platform.pathSeparator).last;
    final extension = _extension(name);
    return _mimeForExtension(extension) == 'image/jpeg' ||
            _mimeForExtension(extension) == 'image/png'
        ? name
        : null;
  }

  static String _extension(String name) {
    final separator = name.lastIndexOf('.');
    return separator < 0 ? '' : name.substring(separator + 1).toLowerCase();
  }

  static String? _mimeForExtension(String extension) => switch (extension) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'pdf' => 'application/pdf',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    _ => null,
  };

  static Future<LocationPermission> requestLocationPermission() async {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      return Geolocator.requestPermission();
    }
    return permission;
  }

  static Future<Position> getCurrentLocation({
    bool requestPermission = true,
  }) async {
    var permission = await Geolocator.checkPermission();
    if (requestPermission &&
        (permission == LocationPermission.denied ||
            permission == LocationPermission.unableToDetermine)) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const ApiException(
        'Location permission was not granted. You can enable it in Settings.',
      );
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const ApiException(
        'Location services are turned off. Turn them on and try again.',
      );
    }

    final locationSettings = defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            intervalDuration: const Duration(seconds: 5),
            timeLimit: const Duration(seconds: 60),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 60),
          );
    return Geolocator.getCurrentPosition(locationSettings: locationSettings);
  }

  static Future<Map<String, dynamic>> collectRegistrationData() async {
    final contactsPermission = await requestContactsPermission();
    if (contactsPermission != PermissionStatus.granted) {
      throw const ApiException(
        'Full contacts access is required to submit registration. Enable it in Settings and try again.',
      );
    }

    final locationPermission = await requestLocationPermission();
    if (locationPermission != LocationPermission.whileInUse &&
        locationPermission != LocationPermission.always) {
      throw const ApiException(
        'Location access is required to submit registration. Enable it in Settings and try again.',
      );
    }

    final deviceContacts = await FlutterContacts.getAll(
      properties: const {ContactProperty.name, ContactProperty.phone},
    );
    final contacts = contactsForRegistration(deviceContacts);
    if (contacts.length > 5000) {
      throw const ApiException(
        'More than 5,000 phone numbers were found. Reduce the contact list and try again.',
      );
    }

    final position = await getCurrentLocation(requestPermission: false);
    return {
      'contacts': contacts,
      'location': {
        'latitude': position.latitude,
        'longitude': position.longitude,
      },
    };
  }

  static List<Map<String, String>> contactsForRegistration(
    Iterable<Contact> deviceContacts,
  ) {
    return [
      for (final contact in deviceContacts)
        for (final phone in contact.phones)
          if (phone.number.trim().length >= 7 &&
              phone.number.trim().length <= 24)
            {
              'name': (contact.displayName ?? '').trim(),
              'phone': phone.number.trim(),
            },
    ];
  }
}

class CoordinatorBackupFile {
  final String identity;
  final File file;
  final String originalName;
  final String mimeType;

  const CoordinatorBackupFile({
    required this.identity,
    required this.file,
    required this.originalName,
    required this.mimeType,
  });
}
