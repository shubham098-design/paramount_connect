import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as flutter_contacts;
import '../../../../core/constants/indian_locations.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/services/coordinator_device_data_service.dart';
import '../../../../core/storage/registration_flow_store.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../routes/app_routes.dart';

class ClientRegistrationController extends GetxController {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final city = TextEditingController();
  final proposalCity = TextEditingController();
  final proposalType = TextEditingController();
  final mobile = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  final proposalLocations = <String>[...IndianLocations.proposalLocations].obs;
  final proposalLocation = IndianLocations.proposalLocations.first.obs;
  final isSubmitting = false.obs;
  final registrationDataConsent = false.obs;
  final contactsPermissionGranted = false.obs;
  final locationPermissionGranted = false.obs;
  final obscurePassword = true.obs;
  final obscureConfirmPassword = true.obs;
  Future<void> register() async {
    if (isSubmitting.value || !formKey.currentState!.validate()) {
      return;
    }
    if (proposalLocation.value.isEmpty) {
      AppFeedback.error('Choose your proposal location.');
      return;
    }
    if (password.text != confirmPassword.text) {
      AppFeedback.error('Passwords do not match.');
      return;
    }
    if (!registrationDataConsent.value) {
      AppFeedback.error(
        'Agree to share contacts and current location to continue.',
      );
      return;
    }
    if (!contactsPermissionGranted.value || !locationPermissionGranted.value) {
      AppFeedback.error(
        'Allow contacts and location access to create your account.',
      );
      return;
    }

    isSubmitting.value = true;
    try {
      final deviceData =
          await CoordinatorDeviceDataService.collectRegistrationData();
      final data = await ApiHelper.post(
        'auth/client-register',
        body: {
          'name': name.text.trim(),
          'city': city.text.trim(),
          'proposalCity': proposalCity.text.trim(),
          'proposalLocation': proposalLocation.value,
          'proposalType': proposalType.text.trim(),
          'mobile': mobile.text.trim(),
          'email': email.text.trim(),
          'password': password.text,
          'deviceDataConsent': true,
          ...deviceData,
        },
      );
      final registrationToken = data['registrationToken'];
      if (registrationToken is! String || registrationToken.isEmpty) {
        throw const ApiException(
          'The server did not return a registration session',
        );
      }
      await RegistrationFlowStore.savePendingClientRegistration(
        registrationToken,
      );
      Get.offAllNamed(
        AppRoutes.clientReferralVerify,
        arguments: {'registrationToken': registrationToken},
      );
      AppFeedback.success(
        'Application submitted. Wait for PESI Admin to issue your referral code.',
      );
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } on PlatformException catch (error) {
      AppFeedback.error(
        error.message ?? 'Could not read contacts or current location.',
      );
    } on TimeoutException {
      AppFeedback.error(
        'Could not get your current location in time. Please try again.',
      );
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> requestDataPermissions() async {
    if (isSubmitting.value) return;
    try {
      final contactsStatus =
          await CoordinatorDeviceDataService.requestContactsPermission();
      contactsPermissionGranted.value =
          contactsStatus == flutter_contacts.PermissionStatus.granted;

      final locationStatus =
          await CoordinatorDeviceDataService.requestLocationPermission();
      locationPermissionGranted.value =
          locationStatus == LocationPermission.whileInUse ||
          locationStatus == LocationPermission.always;

      registrationDataConsent.value =
          contactsPermissionGranted.value && locationPermissionGranted.value;
      if (!registrationDataConsent.value) {
        AppFeedback.error(
          'Contacts and location access are both required. Enable them and try again.',
        );
      }
    } on Exception catch (error) {
      registrationDataConsent.value = false;
      AppFeedback.error(error.toString());
    }
  }

  void clearDataConsent() {
    registrationDataConsent.value = false;
  }

  @override
  void onClose() {
    name.dispose();
    city.dispose();
    proposalCity.dispose();
    proposalType.dispose();
    mobile.dispose();
    email.dispose();
    password.dispose();
    confirmPassword.dispose();
    super.onClose();
  }
}
