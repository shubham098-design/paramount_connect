import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/app_features.dart';
import '../../../core/network/api_helper.dart';
import '../../../core/services/coordinator_device_data_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/helpers.dart';
import 'coordinator_dashboard_controller.dart';
import '../views/coordinator_permission_page.dart';

enum PermStatus { unknown, granted, denied, permanentlyDenied }

enum PermType {
  contacts,
  location,
  liveLocation,
  photos,
  videos,
  notifications,
  documents,
}

class PermissionController extends GetxController with WidgetsBindingObserver {
  PermissionController({required this.enforcementEnabled});

  bool enforcementEnabled;
  final RxMap<PermType, PermStatus> statuses = <PermType, PermStatus>{}.obs;
  final RxSet<PermType> loading = <PermType>{}.obs;
  final RxBool allowingAll = false.obs;
  final RxBool isCheckingStatuses = false.obs;
  final RxBool canDismissPermissionSheet = false.obs;
  final RxBool liveLocationSharingRequested = false.obs;
  final Map<PermType, int> _requestAttempts = {};
  Future<void>? _refreshInProgress;
  bool _observingLifecycle = false;
  bool _permissionSheetOpen = false;
  bool _wasInBackground = false;

  List<PermType> get applicablePermissions => [
    PermType.contacts,
    PermType.location,
    PermType.liveLocation,
    if (AppFeatures.fileUploadsEnabled) ...[
      PermType.photos,
      PermType.videos,
      PermType.notifications,
      if (defaultTargetPlatform == TargetPlatform.android) PermType.documents,
    ],
  ];

  bool get canStartLiveLocationSharing => ApiHelper.userRole != 'client';

  bool get isCoordinatorSignedIn => ApiHelper.userRole == 'coordinator';

  bool get isLiveLocationSharingActive =>
      Get.isRegistered<CoordinatorDashboardController>() &&
      Get.find<CoordinatorDashboardController>()
          .liveLocationSharingEnabled
          .value;

  bool get allGranted =>
      !isCheckingStatuses.value &&
      applicablePermissions.every(
        (permission) => statuses[permission] == PermStatus.granted,
      );

  int get grantedCount => applicablePermissions
      .where((permission) => statuses[permission] == PermStatus.granted)
      .length;

  int get permissionCount => applicablePermissions.length;

  int attemptsFor(PermType permission) => _requestAttempts[permission] ?? 0;

  @override
  void onInit() {
    super.onInit();
    if (enforcementEnabled) enableEnforcement();
  }

  void enableEnforcement() {
    if (isClosed) return;
    enforcementEnabled = true;
    if (!_observingLifecycle) {
      WidgetsBinding.instance.addObserver(this);
      _observingLifecycle = true;
    }
    if (_refreshInProgress == null) unawaited(refreshStatuses());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasInBackground = true;
      return;
    }
    if (state == AppLifecycleState.resumed &&
        _wasInBackground &&
        enforcementEnabled) {
      _wasInBackground = false;
      unawaited(_refreshAndEnforce());
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  Future<void> refreshStatuses() {
    if (isClosed) return Future<void>.value();
    return _refreshInProgress ??= _readStatuses().whenComplete(() {
      _refreshInProgress = null;
    });
  }

  Future<void> _readStatuses() async {
    isCheckingStatuses.value = true;
    try {
      for (final permission in applicablePermissions) {
        if (isClosed) return;
        try {
          final status = switch (permission) {
            PermType.contacts => _fromName(
              permission,
              (await CoordinatorDeviceDataService.checkContactsPermission())
                  .name,
            ),
            PermType.location => _fromLocation(
              await Geolocator.checkPermission(),
            ),
            PermType.liveLocation => _fromPermissionStatus(
              permission,
              await ph.Permission.locationAlways.status,
            ),
            PermType.photos =>
              (await CoordinatorDeviceDataService.hasPhotoLibraryAccess())
                  ? PermStatus.granted
                  : _fromName(permission, 'denied'),
            PermType.videos => await _readVideosStatus(),
            PermType.notifications => _fromPermissionStatus(
              permission,
              await ph.Permission.notification.status,
            ),
            PermType.documents =>
              (await CoordinatorDeviceDataService.hasDocumentStoragePermission())
                  ? PermStatus.granted
                  : _fromName(permission, 'denied'),
          };
          if (isClosed) return;
          if (statuses[permission] != status) statuses[permission] = status;
        } on PlatformException catch (error, stackTrace) {
          debugPrint(
            'Could not check coordinator ${permission.name} permission: '
            '$error\n$stackTrace',
          );
          if (isClosed) return;
          final status = _fromName(permission, 'denied');
          if (statuses[permission] != status) statuses[permission] = status;
        }
      }
      final preferences = await SharedPreferences.getInstance();
      liveLocationSharingRequested.value =
          preferences.getBool(ApiHelper.liveLocationSharingRequestedKey) ??
          false;
    } finally {
      if (!isClosed) isCheckingStatuses.value = false;
    }
  }

  Future<void> _refreshAndEnforce() async {
    if (loading.isNotEmpty) return;
    await refreshStatuses();
    if (isClosed || !enforcementEnabled) return;
    if (!allGranted) openPermissionSheet();
  }

  Future<PermStatus> requestPermission(PermType permission) async {
    if (isClosed || isCheckingStatuses.value || loading.contains(permission)) {
      return statuses[permission] ?? PermStatus.unknown;
    }
    loading.add(permission);
    _requestAttempts[permission] = attemptsFor(permission) + 1;
    try {
      final result = switch (permission) {
        PermType.contacts => _fromName(
          permission,
          (await CoordinatorDeviceDataService.requestContactsPermission()).name,
        ),
        PermType.location => _fromLocation(
          await CoordinatorDeviceDataService.requestLocationPermission(),
        ),
        PermType.liveLocation => _fromPermissionStatus(
          permission,
          await _requestLiveLocationPermission(),
        ),
        PermType.photos => _fromPermissionStatus(
          permission,
          await CoordinatorDeviceDataService.requestPhotosPermission(),
        ),
        PermType.videos => await _requestVideosPermission(),
        PermType.notifications => _fromPermissionStatus(
          permission,
          await CoordinatorDeviceDataService.requestNotificationPermission(),
        ),
        PermType.documents => _fromPermissionStatus(
          permission,
          await CoordinatorDeviceDataService.requestDocumentStoragePermission(),
        ),
      };
      if (isClosed) return result;
      statuses[permission] = result;
      if (permission == PermType.liveLocation && result == PermStatus.granted) {
        await _enableLiveLocationSharing();
      }
      return result;
    } on PlatformException catch (error, stackTrace) {
      debugPrint(
        'Could not request coordinator ${permission.name} permission: '
        '$error\n$stackTrace',
      );
      if (isClosed) return PermStatus.denied;
      final result = _fromName(permission, 'denied');
      statuses[permission] = result;
      return result;
    } finally {
      if (!isClosed) {
        loading.remove(permission);
      }
    }
  }

  Future<void> requestAll() async {
    if (isClosed || isCheckingStatuses.value || allowingAll.value) return;
    allowingAll.value = true;
    try {
      for (final permission in applicablePermissions) {
        if (isClosed) return;
        if (statuses[permission] == PermStatus.granted) continue;
        final result = await requestPermission(permission);
        if (isClosed || result == PermStatus.permanentlyDenied) return;
      }
    } finally {
      if (!isClosed) allowingAll.value = false;
    }
  }

  Future<void> openSettings() async {
    if (isClosed) return;
    try {
      final opened = await ph.openAppSettings();
      if (isClosed) return;
      if (!opened) debugPrint('Could not open app settings.');
    } on PlatformException catch (error, stackTrace) {
      debugPrint('Could not open app settings: $error\n$stackTrace');
    }
  }

  void openPermissionSheet() {
    if (isClosed || !enforcementEnabled || _permissionSheetOpen) return;
    _permissionSheetOpen = true;
    canDismissPermissionSheet.value = false;
    unawaited(
      Get.bottomSheet<void>(
        const CoordinatorPermissionPage(),
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        backgroundColor: const Color(0x00000000),
        barrierColor: AppColors.navy.withValues(alpha: 0.35),
      ).whenComplete(() => _permissionSheetOpen = false),
    );
  }

  void continueAfterPermissions() {
    if (isClosed || !allGranted || !_permissionSheetOpen) return;
    canDismissPermissionSheet.value = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isClosed && _permissionSheetOpen) Get.back<void>();
    });
  }

  Future<ph.PermissionStatus> _requestLiveLocationPermission() async {
    var location = await Geolocator.checkPermission();
    if (location == LocationPermission.denied ||
        location == LocationPermission.unableToDetermine) {
      location = await CoordinatorDeviceDataService.requestLocationPermission();
    }
    if (location == LocationPermission.deniedForever) {
      return ph.PermissionStatus.permanentlyDenied;
    }
    if (location != LocationPermission.whileInUse &&
        location != LocationPermission.always) {
      return ph.PermissionStatus.denied;
    }
    return ph.Permission.locationAlways.request();
  }

  Future<void> _enableLiveLocationSharing() async {
    if (ApiHelper.userRole == 'client') return;
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool(
        ApiHelper.liveLocationSharingRequestedKey,
        true,
      );
      if (!saved) {
        AppFeedback.error(
          'Could not save your live location choice. Try again.',
        );
        return;
      }
      liveLocationSharingRequested.value = true;

      if (ApiHelper.userRole == 'coordinator' &&
          Get.isRegistered<CoordinatorDashboardController>()) {
        final coordinator = Get.find<CoordinatorDashboardController>();
        if (!coordinator.liveLocationSharingEnabled.value) {
          await coordinator.setLiveLocationSharingEnabled(true);
        }
      }
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not save live location sharing choice: $error\n$stackTrace',
      );
      AppFeedback.error('Could not enable live location sharing. Try again.');
    }
  }

  PermStatus _fromPermissionStatus(
    PermType permission,
    ph.PermissionStatus status,
  ) {
    if (status.isGranted ||
        status.isLimited ||
        (permission == PermType.notifications && status.isProvisional)) {
      return PermStatus.granted;
    }
    return _fromName(
      permission,
      status.isPermanentlyDenied ? 'permanentlyDenied' : status.name,
    );
  }

  Future<PermStatus> _readVideosStatus() async {
    final videos = await ph.Permission.videos.status;
    if (isClosed) return PermStatus.denied;
    if (videos.isGranted || videos.isLimited) return PermStatus.granted;

    if (defaultTargetPlatform == TargetPlatform.android) {
      final storage = await ph.Permission.storage.status;
      if (isClosed) return PermStatus.denied;
      if (storage.isGranted) return PermStatus.granted;
    }

    return _fromPermissionStatus(PermType.videos, videos);
  }

  Future<PermStatus> _requestVideosPermission() async {
    final currentVideoStatus = await ph.Permission.videos.status;
    if (isClosed) return PermStatus.denied;
    if (currentVideoStatus.isGranted || currentVideoStatus.isLimited) {
      return PermStatus.granted;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final currentStorageStatus = await ph.Permission.storage.status;
      if (isClosed) return PermStatus.denied;
      if (currentStorageStatus.isGranted) return PermStatus.granted;
    }

    final videoStatus =
        await CoordinatorDeviceDataService.requestVideosPermission();
    if (isClosed) return PermStatus.denied;
    if (videoStatus.isGranted || videoStatus.isLimited) {
      return PermStatus.granted;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final storageStatus = await ph.Permission.storage.request();
      if (isClosed) return PermStatus.denied;
      if (storageStatus.isGranted) return PermStatus.granted;
    }

    return _fromPermissionStatus(PermType.videos, videoStatus);
  }

  PermStatus _fromLocation(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.whileInUse ||
        LocationPermission.always => PermStatus.granted,
        LocationPermission.deniedForever => PermStatus.permanentlyDenied,
        LocationPermission.denied || LocationPermission.unableToDetermine =>
          _fromName(PermType.location, 'denied'),
      };

  PermStatus _fromName(PermType permission, String name) {
    final normalized = name.toLowerCase();
    if (normalized == 'granted' ||
        normalized == 'limited' ||
        normalized == 'provisional') {
      return PermStatus.granted;
    }
    if (normalized.contains('permanent') ||
        normalized.contains('forever') ||
        attemptsFor(permission) >= 2) {
      return PermStatus.permanentlyDenied;
    }
    return PermStatus.denied;
  }
}
