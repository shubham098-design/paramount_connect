import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/services/coordinator_device_data_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../routes/app_routes.dart';
import '../../client_home/controllers/client_home_controller.dart';

class ClientProfileController extends GetxController {
  final name = TextEditingController();
  final city = TextEditingController();
  final proposalCity = TextEditingController();
  final proposalLocation = TextEditingController();
  final proposalType = TextEditingController();
  final mobile = ''.obs;
  final email = ''.obs;
  final hasProfilePhoto = false.obs;
  final liveLocationEnabled = false.obs;
  final photoBytes = Rxn<Uint8List>();
  final isLoading = true.obs;
  final isSaving = false.obs;
  final isLoggingOut = false.obs;
  final isProcessingPhoto = false.obs;
  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    try {
      final data = await ApiHelper.get('client/profile');
      name.text = data['name']?.toString() ?? '';
      city.text = data['city']?.toString() ?? '';
      proposalCity.text = data['proposalCity']?.toString() ?? '';
      proposalLocation.text = data['proposalLocation']?.toString() ?? '';
      proposalType.text = data['proposalType']?.toString() ?? '';
      mobile.value = data['mobile']?.toString() ?? '';
      email.value = data['email']?.toString() ?? '';
      hasProfilePhoto.value = data['hasProfilePhoto'] == true;
      // Temporarily kept on for testing; this control cannot be turned off.
      liveLocationEnabled.value = true;
      if (hasProfilePhoto.value) {
        photoBytes.value = await ApiHelper.getBytes('client/profile/photo');
      }
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> save() async {
    if (isSaving.value) return;
    isSaving.value = true;
    try {
      await ApiHelper.patch(
        'client/profile',
        body: {
          'name': name.text.trim(),
          'city': city.text.trim(),
          'proposalCity': proposalCity.text.trim(),
          'proposalLocation': proposalLocation.text.trim(),
          'proposalType': proposalType.text.trim(),
        },
      );
      AppFeedback.success('Profile updated.');
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> pickAndUploadPhoto() async {
    if (isProcessingPhoto.value) return;
    isProcessingPhoto.value = true;
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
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

      final bytes = await cropped.readAsBytes();
      await ApiHelper.postMultipart(
        'client/profile/photo',
        bytes: bytes,
        fileName: 'profile_photo.jpg',
        mimeType: 'image/jpeg',
      );
      photoBytes.value = bytes;
      hasProfilePhoto.value = true;
      if (Get.isRegistered<ClientHomeController>()) {
        Get.find<ClientHomeController>().profilePhotoBytes.value = bytes;
      }
      AppFeedback.success('Profile photo updated.');
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not update profile photo: $error\n$stackTrace');
      AppFeedback.error(
        'Could not update the profile photo. Please try again.',
      );
    } finally {
      isProcessingPhoto.value = false;
    }
  }

  Future<void> signOut() async {
    if (isLoggingOut.value) return;
    isLoggingOut.value = true;
    try {
      String? logoutError;
      final refreshToken = ApiHelper.refreshToken;
      if (refreshToken != null && refreshToken.isNotEmpty) {
        try {
          await ApiHelper.post(
            'auth/logout',
            body: {'refreshToken': refreshToken},
          );
        } on ApiException catch (error) {
          logoutError = error.message;
        }
      }

      await ApiHelper.clearTokens();
      Get.offAllNamed(AppRoutes.roleSelect);
      if (logoutError == null) {
        AppFeedback.success('Logged out successfully');
      } else {
        AppFeedback.error(
          'Logged out on this device, but the server session could not be revoked: $logoutError',
        );
      }
    } finally {
      isLoggingOut.value = false;
    }
  }

  Future<void> setLiveLocation(bool enabled) async {
    if (!enabled) {
      liveLocationEnabled.value = true;
      return;
    }
    final permission =
        await CoordinatorDeviceDataService.requestLocationPermission();
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      AppFeedback.error('Location permission is required.');
      return;
    }
    final position = await CoordinatorDeviceDataService.getCurrentLocation(
      requestPermission: false,
    );
    await ApiHelper.post(
      'client/live-location/start',
      body: {
        'consent': true,
        'location': {
          'latitude': position.latitude,
          'longitude': position.longitude,
        },
      },
    );
    if (Get.isRegistered<ClientHomeController>()) {
      await Get.find<ClientHomeController>().startLiveLocation(
        startSession: false,
      );
    }
    liveLocationEnabled.value = enabled;
  }

  @override
  void onClose() {
    name.dispose();
    city.dispose();
    proposalCity.dispose();
    proposalLocation.dispose();
    proposalType.dispose();
    super.onClose();
  }
}
