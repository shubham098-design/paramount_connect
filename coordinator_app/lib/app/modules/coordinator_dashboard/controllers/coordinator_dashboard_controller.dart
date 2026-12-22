import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_helper.dart';
import '../../../core/storage/profile_photo_storage.dart';
import '../../../core/services/coordinator_auto_sync_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/helpers.dart';
import '../../../data/models/coordinator_model.dart';
import '../../coordinator_home/credentials/controllers/credentials_controller.dart';
import '../../coordinator_home/documents/controllers/documents_controller.dart';
import '../../coordinator_home/id_card/controllers/id_card_controller.dart';
import 'coordinator_controller.dart';
import '../../../routes/app_routes.dart';
import '../widgets/photo_picker_sheet.dart';

class CoordinatorDashboardController extends CoordinatorController {
  final coordinatorProfile = Rxn<CoordinatorModel>();
  final isLoadingCoordinatorProfile = true.obs;
  final coordinatorProfileErrorMessage = ''.obs;
  final isSessionExpired = false.obs;
  final selectedTab = 0.obs;
  final clientsTabOpened = false.obs;
  final profileStateOptions = <String>[].obs;
  final maxProfileOperatingStates = 4.obs;
  final isLoadingProfileOptions = false.obs;
  final profileOptionsErrorMessage = ''.obs;
  final isSavingProfile = false.obs;
  final isLoggingOut = false.obs;
  final liveLocationSharingEnabled = false.obs;
  final isChangingLiveLocationSharing = false.obs;
  final profileImage = Rxn<File>();
  final isProcessingProfileImage = false.obs;
  Timer? _liveLocationTimer;
  StreamSubscription<Position>? _liveLocationSubscription;
  bool _isSendingLiveLocationUpdate = false;
  bool _hasShownLiveLocationUpdateError = false;
  bool _hasSessionAccess = true;

  static const memberSinceLabel = 'Jan 2024';
  static const _liveLocationChannel = MethodChannel('pesi/live_location');
  static const _forceLiveLocationSharingOn = true;

  @override
  void onInit() {
    super.onInit();
    if (_forceLiveLocationSharingOn) {
      liveLocationSharingEnabled.value = true;
    }
    unawaited(loadCoordinatorProfile());
    unawaited(_restoreLiveLocationServiceState());
  }

  @override
  void onClose() {
    _liveLocationTimer?.cancel();
    _liveLocationTimer = null;
    unawaited(_liveLocationSubscription?.cancel());
    _liveLocationSubscription = null;
    super.onClose();
  }

  Future<void> loadProfileImage() async {
    final coordinator = coordinatorProfile.value;
    if (coordinator == null) return;
    final coordinatorId = coordinator.id;
    if (coordinatorId.isEmpty || coordinatorId == '-') {
      return;
    }
    try {
      final path = await ProfilePhotoStorage.readPath(coordinatorId);
      File? cachedFile;
      if (path != null && path.isNotEmpty) {
        final file = File(path);
        if (await file.exists()) {
          cachedFile = file;
        } else {
          await ProfilePhotoStorage.clearPath(coordinatorId);
        }
      }

      if (!coordinator.hasProfilePhoto) {
        profileImage.value = cachedFile;
        if (cachedFile != null) {
          isProcessingProfileImage.value = true;
          try {
            await uploadProfilePhoto(cachedFile, showSuccess: false);
          } on Exception catch (error, stackTrace) {
            debugPrint(
              'Could not migrate the saved profile photo: $error\n$stackTrace',
            );
          } finally {
            isProcessingProfileImage.value = false;
          }
        }
        return;
      }

      try {
        profileImage.value = await ProfilePhotoStorage.fetchFromServer(
          coordinatorId,
        );
      } on Exception catch (error, stackTrace) {
        debugPrint(
          'Could not fetch profile photo from server: $error\n$stackTrace',
        );
        profileImage.value = cachedFile;
      }
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not load profile photo: $error\n$stackTrace');
      _showPhotoError('Could not load the saved profile photo.');
    }
  }

  Future<void> pickProfilePhoto() async {
    if (isProcessingProfileImage.value) return;
    final action = await Get.bottomSheet<ProfilePhotoAction>(
      PhotoPickerSheet(hasPhoto: profileImage.value != null),
      isScrollControlled: false,
      backgroundColor: AppColors.white,
    );
    if (action == null) return;
    if (action == ProfilePhotoAction.removePhoto) {
      await removeProfilePhoto();
      return;
    }

    isProcessingProfileImage.value = true;
    try {
      if (!await _requestPhotoPermission(action)) return;

      final source = action == ProfilePhotoAction.takePhoto
          ? ImageSource.camera
          : ImageSource.gallery;
      final picked = await ImagePicker().pickImage(source: source);
      if (picked == null) return;

      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        maxWidth: 800,
        maxHeight: 800,
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 80,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop profile photo',
            toolbarColor: AppColors.navy,
            toolbarWidgetColor: AppColors.onNavy,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            cropStyle: CropStyle.circle,
            aspectRatioPresets: const [CropAspectRatioPreset.square],
          ),
          IOSUiSettings(
            title: 'Crop profile photo',
            aspectRatioLockEnabled: true,
            cropStyle: CropStyle.circle,
            aspectRatioPresets: const [CropAspectRatioPreset.square],
          ),
        ],
      );
      if (cropped == null) return;

      await uploadProfilePhoto(File(cropped.path));
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not update profile photo: $error\n$stackTrace');
      _showPhotoError('Could not update the profile photo. Please try again.');
    } finally {
      isProcessingProfileImage.value = false;
    }
  }

  Future<bool> _requestPhotoPermission(ProfilePhotoAction action) async {
    final permission = switch (action) {
      ProfilePhotoAction.takePhoto => Permission.camera,
      ProfilePhotoAction.chooseFromGallery when Platform.isIOS =>
        Permission.photos,
      _ => null,
    };
    if (permission == null) return true;

    var status = await permission.status;
    if (status.isGranted || status.isLimited) return true;
    if (!status.isPermanentlyDenied && !status.isRestricted) {
      status = await permission.request();
      if (status.isGranted || status.isLimited) return true;
    }

    if (status.isPermanentlyDenied || status.isRestricted) {
      await _showPermissionSettingsDialog();
    } else {
      _showPhotoError('Allow photo access to continue.');
    }
    return false;
  }

  Future<void> _showPermissionSettingsDialog() async {
    await Get.dialog<void>(
      AlertDialog(
        title: const Text('Permission required'),
        content: const Text(
          'Allow camera or photo access in Settings to update your profile photo.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              Get.back();
              await openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  Future<void> uploadProfilePhoto(File file, {bool showSuccess = true}) async {
    final coordinatorId = coordinatorProfile.value?.id;
    if (coordinatorId == null ||
        coordinatorId.isEmpty ||
        coordinatorId == '-') {
      throw Exception('Coordinator profile is not ready.');
    }
    if (!await file.exists()) {
      throw Exception('The selected profile photo is no longer available.');
    }

    final previousFile = profileImage.value;
    final response = await ApiHelper.postMultipart(
      'coordinator/profile/photo',
      bytes: await file.readAsBytes(),
      fileName: file.uri.pathSegments.last,
      mimeType: 'image/jpeg',
    );
    if (response['hasProfilePhoto'] != true) {
      throw const ApiException(
        'The server did not confirm the profile photo upload',
      );
    }

    final directory = await getApplicationDocumentsDirectory();
    final destination = File(
      '${directory.path}${Platform.pathSeparator}'
      'coordinator_profile_photo_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    final savedFile = await file.copy(destination.path);
    await ProfilePhotoStorage.savePath(coordinatorId, savedFile.path);
    profileImage.value = savedFile;
    if (Get.isRegistered<IdCardController>()) {
      Get.find<IdCardController>().profileImage.value = savedFile;
    }
    if (previousFile != null &&
        previousFile.path != savedFile.path &&
        await previousFile.exists()) {
      try {
        await previousFile.delete();
      } on Exception catch (error, stackTrace) {
        debugPrint(
          'Could not remove the previous profile photo: $error\n$stackTrace',
        );
      }
    }
    if (showSuccess) Get.snackbar('Success', 'Profile photo updated');
  }

  Future<void> removeProfilePhoto() async {
    try {
      final coordinatorId = coordinatorProfile.value?.id;
      if (coordinatorId == null ||
          coordinatorId.isEmpty ||
          coordinatorId == '-') {
        throw Exception('Coordinator profile is not ready.');
      }
      final currentFile = profileImage.value;
      await ApiHelper.delete('coordinator/profile/photo');
      await ProfilePhotoStorage.clearPath(coordinatorId);
      profileImage.value = null;
      if (Get.isRegistered<IdCardController>()) {
        Get.find<IdCardController>().profileImage.value = null;
      }
      if (currentFile != null && await currentFile.exists()) {
        await currentFile.delete();
      }
      Get.snackbar('Success', 'Profile photo removed');
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not remove profile photo: $error\n$stackTrace');
      _showPhotoError('Could not remove the profile photo. Please try again.');
    }
  }

  void _showPhotoError(String message) {
    Get.snackbar('Error', message);
  }

  Future<void> setLiveLocationSharingEnabled(bool enabled) async {
    if (!_hasSessionAccess) return;
    if (isChangingLiveLocationSharing.value) return;
    if (_forceLiveLocationSharingOn && !enabled) {
      liveLocationSharingEnabled.value = true;
      return;
    }
    if (!enabled) {
      await stopLiveLocationSharing();
      return;
    }

    isChangingLiveLocationSharing.value = true;
    var backendSessionStarted = false;
    try {
      await _requestLiveLocationPermissions();
      final position = await _getLiveLocationPosition();
      await ApiHelper.post(
        'coordinator/live-location/start',
        body: {
          'consent': true,
          'location': {
            'latitude': position.latitude,
            'longitude': position.longitude,
          },
        },
      );
      backendSessionStarted = true;
      if (!_hasSessionAccess) return;

      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool(
        ApiHelper.liveLocationSharingRequestedKey,
        true,
      );
      if (!saved) {
        throw const ApiException(
          'Could not save your live location sharing choice.',
        );
      }
      if (!_hasSessionAccess) {
        await preferences.setBool(
          ApiHelper.liveLocationSharingRequestedKey,
          false,
        );
        return;
      }
      liveLocationSharingEnabled.value = true;
      _hasShownLiveLocationUpdateError = false;
      if (Platform.isAndroid) {
        await _liveLocationChannel.invokeMethod<void>('start', {
          'baseUrl': ApiHelper.baseUrl,
          'role': 'coordinator',
        });
      } else if (Platform.isIOS) {
        await _liveLocationSubscription?.cancel();
        _liveLocationSubscription = Geolocator.getPositionStream(
          locationSettings: AppleSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 0,
            pauseLocationUpdatesAutomatically: false,
            allowBackgroundLocationUpdates: true,
            showBackgroundLocationIndicator: true,
          ),
        ).listen((position) => unawaited(_sendLiveLocationUpdate(position)));
      } else {
        _startLiveLocationTimer();
      }
      AppFeedback.success('Live location sharing is on');
    } on ApiException catch (error) {
      if (backendSessionStarted) await _rollbackLiveLocationStart();
      AppFeedback.error(error.message);
    } on Exception catch (error, stackTrace) {
      if (backendSessionStarted) await _rollbackLiveLocationStart();
      debugPrint('Could not start live location sharing: $error\n$stackTrace');
      AppFeedback.error('Could not start live location sharing. Try again.');
    } finally {
      isChangingLiveLocationSharing.value = false;
    }
  }

  Future<bool> stopLiveLocationSharing({bool reportErrors = true}) async {
    if (isChangingLiveLocationSharing.value) return false;
    isChangingLiveLocationSharing.value = true;
    liveLocationSharingEnabled.value = false;
    await _clearLiveLocationSharingRequest();
    if (Platform.isAndroid) {
      await _liveLocationChannel.invokeMethod<void>('stop');
    } else {
      _liveLocationTimer?.cancel();
      _liveLocationTimer = null;
      await _liveLocationSubscription?.cancel();
      _liveLocationSubscription = null;
    }
    try {
      await ApiHelper.post('coordinator/live-location/stop', body: const {});
      return true;
    } on ApiException catch (error) {
      if (reportErrors) AppFeedback.error(error.message);
      return false;
    } finally {
      isChangingLiveLocationSharing.value = false;
    }
  }

  Future<void> _restoreLiveLocationServiceState() async {
    if (_forceLiveLocationSharingOn) {
      await setLiveLocationSharingEnabled(true);
      return;
    }
    try {
      final preferences = await SharedPreferences.getInstance();
      final sharingRequested = preferences.getBool(
        ApiHelper.liveLocationSharingRequestedKey,
      );
      if (sharingRequested != false) {
        await setLiveLocationSharingEnabled(true);
      } else if (Platform.isAndroid) {
        await _liveLocationChannel.invokeMethod<void>('stop');
      }
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not restore live location status: $error\n$stackTrace');
    }
  }

  Future<void> _clearLiveLocationSharingRequest() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(
        ApiHelper.liveLocationSharingRequestedKey,
        false,
      );
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not clear the saved live location choice: $error\n$stackTrace',
      );
    }
  }

  Future<void> _stopBackendLiveLocation() async {
    try {
      await ApiHelper.post('coordinator/live-location/stop', body: const {});
    } on ApiException catch (error) {
      debugPrint('Could not clear the live location session: ${error.message}');
    }
  }

  Future<void> _rollbackLiveLocationStart() async {
    _liveLocationTimer?.cancel();
    _liveLocationTimer = null;
    if (Platform.isAndroid) {
      await _liveLocationChannel.invokeMethod<void>('stop');
    } else {
      await _liveLocationSubscription?.cancel();
      _liveLocationSubscription = null;
    }
    await _stopBackendLiveLocation();
  }

  Future<void> _requestLiveLocationPermissions() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const ApiException(
        'Turn on location services to share your live location.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      await _showLiveLocationSettingsDialog();
      throw const ApiException(
        'Location permission is blocked. Enable it in Settings to continue.',
      );
    }
    if (permission == LocationPermission.denied) {
      throw const ApiException(
        'Allow location access to share your live location.',
      );
    }

    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw const ApiException(
        'Allow location access to share your live location.',
      );
    }
  }

  Future<void> _showLiveLocationSettingsDialog() async {
    await Get.dialog<void>(
      AlertDialog(
        title: const Text('Location permission required'),
        content: const Text(
          'Set location access to “Allow all the time” to keep sharing while the app is in the background.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              Get.back();
              await openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  Future<Position> _getLiveLocationPosition() {
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 30),
      ),
    );
  }

  void _startLiveLocationTimer() {
    _liveLocationTimer?.cancel();
    _liveLocationTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (!liveLocationSharingEnabled.value) return;
      try {
        final position = await _getLiveLocationPosition();
        await _sendLiveLocationUpdate(position);
      } on Exception {
        // Keep the enabled state; the next update will retry.
      }
    });
  }

  Future<void> _sendLiveLocationUpdate(Position position) async {
    if (!_hasSessionAccess ||
        !liveLocationSharingEnabled.value ||
        _isSendingLiveLocationUpdate) {
      return;
    }
    _isSendingLiveLocationUpdate = true;
    try {
      await ApiHelper.post(
        'coordinator/live-location/update',
        body: {'latitude': position.latitude, 'longitude': position.longitude},
      );
      _hasShownLiveLocationUpdateError = false;
    } on ApiException catch (error) {
      if (!_hasShownLiveLocationUpdateError) {
        AppFeedback.error('Live location update failed: ${error.message}');
        _hasShownLiveLocationUpdateError = true;
      }
      if (error.code == 'LOCATION_SHARING_INACTIVE') {
        unawaited(stopLiveLocationSharing(reportErrors: false));
      }
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not send live location update: $error\n$stackTrace');
      if (!_hasShownLiveLocationUpdateError) {
        AppFeedback.error('Live location update failed. Retrying shortly.');
        _hasShownLiveLocationUpdateError = true;
      }
    } finally {
      _isSendingLiveLocationUpdate = false;
    }
  }

  Future<void> loadCoordinatorProfile() async {
    isLoadingCoordinatorProfile.value = true;
    coordinatorProfileErrorMessage.value = '';
    try {
      final data = await ApiHelper.get('coordinator/profile');
      coordinatorProfile.value = CoordinatorModel.fromJson(data);
      isSessionExpired.value = false;
      await loadProfileImage();
    } on ApiException catch (error) {
      coordinatorProfileErrorMessage.value = error.message;
      isSessionExpired.value =
          error.statusCode == 401 ||
          error.code == 'INVALID_TOKEN' ||
          error.code == 'INVALID_REFRESH_TOKEN' ||
          error.code == 'UNAUTHORIZED';
      if (isSessionExpired.value) {
        unawaited(_stopLocationAfterSessionExpiry());
      }
    } finally {
      isLoadingCoordinatorProfile.value = false;
    }
  }

  Future<void> _stopLocationAfterSessionExpiry() async {
    liveLocationSharingEnabled.value = false;
    await _clearLiveLocationSharingRequest();
    _liveLocationTimer?.cancel();
    _liveLocationTimer = null;
  }

  Future<void> handleSessionAccessRevoked() async {
    _hasSessionAccess = false;
    isSessionExpired.value = true;
    liveLocationSharingEnabled.value = false;
    await _clearLiveLocationSharingRequest();
    _liveLocationTimer?.cancel();
    _liveLocationTimer = null;
    await _liveLocationSubscription?.cancel();
    _liveLocationSubscription = null;
  }

  Future<void> signInAgain() async {
    await _stopLocationAfterSessionExpiry();
    try {
      await ApiHelper.post('coordinator/live-location/stop', body: const {});
    } on ApiException catch (error) {
      debugPrint('Could not clear expired live location: ${error.message}');
    }
    await ApiHelper.clearTokens();
    try {
      await CoordinatorAutoSyncService.setEnabled(false);
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not stop automatic backup after expiry: $error\n$stackTrace',
      );
    }
    _clearCoordinatorScreenControllers();
    if (Get.isRegistered<CoordinatorController>()) {
      Get.delete<CoordinatorController>(force: true);
    }
    Get.offAllNamed(AppRoutes.login);
  }

  Future<void> loadProfileEditOptions() async {
    isLoadingProfileOptions.value = true;
    profileOptionsErrorMessage.value = '';
    try {
      final data = await ApiHelper.get('config/options');
      final rawStates = data['allowedStates'];
      final rawMaximum = data['maxOperatingStates'];
      if (rawStates is! List ||
          rawStates.isEmpty ||
          rawStates.any((state) => state is! String || state.trim().isEmpty)) {
        throw const ApiException(
          'The server returned invalid operating state options',
        );
      }
      if (rawMaximum is! num ||
          rawMaximum < 1 ||
          rawMaximum != rawMaximum.toInt()) {
        throw const ApiException(
          'The server returned an invalid operating state limit',
        );
      }
      profileStateOptions.assignAll(
        rawStates.cast<String>().map((state) => state.trim()).toSet(),
      );
      maxProfileOperatingStates.value = rawMaximum.toInt();
    } on ApiException catch (error) {
      profileOptionsErrorMessage.value = error.message;
    } finally {
      isLoadingProfileOptions.value = false;
    }
  }

  Future<bool> updateCoordinatorProfile(Map<String, dynamic> profile) async {
    if (isSavingProfile.value) return false;
    isSavingProfile.value = true;
    try {
      final data = await ApiHelper.patch('coordinator/profile', body: profile);
      coordinatorProfile.value = CoordinatorModel.fromJson(data);
      if (Get.isRegistered<IdCardController>()) {
        Get.find<IdCardController>().coordinator.value =
            coordinatorProfile.value;
      }
      AppFeedback.success('Profile updated successfully');
      return true;
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
      return false;
    } finally {
      isSavingProfile.value = false;
    }
  }

  Future<void> logout() async {
    if (isLoggingOut.value) return;
    isLoggingOut.value = true;
    try {
      final logoutErrors = <String>[];
      await _clearLiveLocationSharingRequest();
      if (liveLocationSharingEnabled.value) {
        final locationStopped = await stopLiveLocationSharing(
          reportErrors: false,
        );
        if (!locationStopped) {
          logoutErrors.add('Live location may remain visible briefly.');
        }
      }

      final refreshToken = ApiHelper.refreshToken;
      if (refreshToken != null && refreshToken.isNotEmpty) {
        try {
          await ApiHelper.post(
            'auth/logout',
            body: {'refreshToken': refreshToken},
          );
        } on ApiException catch (error) {
          logoutErrors.add(
            'The server session could not be revoked: ${error.message}',
          );
        }
      }

      await ApiHelper.clearTokens();
      try {
        await CoordinatorAutoSyncService.setEnabled(false);
      } on Exception catch (error, stackTrace) {
        debugPrint(
          'Could not cancel automatic media backup: $error\n$stackTrace',
        );
        logoutErrors.add('Automatic backup could not be cancelled.');
      }
      _clearCoordinatorScreenControllers();
      if (Get.isRegistered<CoordinatorController>()) {
        Get.delete<CoordinatorController>(force: true);
      }
      Get.offAllNamed(AppRoutes.roleSelect);
      if (logoutErrors.isEmpty) {
        AppFeedback.success('Logged out successfully');
      } else {
        AppFeedback.error(
          'Logged out on this device. ${logoutErrors.join(' ')}',
        );
      }
    } finally {
      isLoggingOut.value = false;
    }
  }

  void changeTab(int index) {
    if (index == 1) clientsTabOpened.value = true;
    selectedTab.value = index;
  }

  void _clearCoordinatorScreenControllers() {
    if (Get.isRegistered<IdCardController>()) {
      Get.delete<IdCardController>(force: true);
    }
    if (Get.isRegistered<DocumentsController>()) {
      Get.delete<DocumentsController>(force: true);
    }
    if (Get.isRegistered<CredentialsController>()) {
      Get.delete<CredentialsController>(force: true);
    }
  }

  bool handleSystemBack() {
    if (selectedTab.value == 0) return true;
    selectedTab.value = 0;
    return false;
  }
}
