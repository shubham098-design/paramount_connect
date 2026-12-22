import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/storage/registration_flow_store.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../routes/app_routes.dart';

class ClientReferralController extends GetxController {
  final formKey = GlobalKey<FormState>();
  final referralCode = TextEditingController();
  final status = ''.obs;
  final isLoading = false.obs;
  final isLoadingStatus = true.obs;
  final errorMessage = ''.obs;
  String registrationToken = '';

  bool get canEnterCode => status.value == 'referral_sent';

  @override
  void onInit() {
    super.onInit();
    final arguments = Get.arguments;
    if (arguments is Map && arguments['registrationToken'] is String) {
      registrationToken = arguments['registrationToken'] as String;
    } else {
      unawaited(_restorePendingRegistration());
      return;
    }
    unawaited(refreshStatus());
  }

  Future<void> _restorePendingRegistration() async {
    final pending = await RegistrationFlowStore.loadPendingClientRegistration();
    if (pending == null) {
      errorMessage.value = 'No saved client application was found.';
      isLoadingStatus.value = false;
      return;
    }
    registrationToken = pending;
    await refreshStatus();
  }

  Future<void> refreshStatus() async {
    if (registrationToken.isEmpty) {
      errorMessage.value = 'Registration session is missing.';
      isLoadingStatus.value = false;
      return;
    }
    isLoadingStatus.value = true;
    errorMessage.value = '';
    try {
      final token = Uri.encodeQueryComponent(registrationToken);
      final data = await ApiHelper.get(
        'auth/client-register/status?registrationToken=$token',
      );
      status.value = data['status']?.toString() ?? '';
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } finally {
      isLoadingStatus.value = false;
    }
  }

  Future<void> verify() async {
    if (!canEnterCode ||
        !(formKey.currentState?.validate() ?? false) ||
        isLoading.value) {
      return;
    }
    isLoading.value = true;
    try {
      final data = await ApiHelper.post(
        'auth/client-register/complete',
        body: {
          'registrationToken': registrationToken,
          'referralCode': referralCode.text.trim(),
        },
      );
      await ApiHelper.saveTokens(data);
      await RegistrationFlowStore.clearPendingClientRegistration();
      AppFeedback.success('Client account created.');
      Get.offAllNamed(AppRoutes.clientHome);
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> continueToSignIn() async {
    await RegistrationFlowStore.clearPendingClientRegistration();
    Get.offAllNamed(AppRoutes.clientLogin);
  }

  @override
  void onClose() {
    referralCode.dispose();
    super.onClose();
  }
}
