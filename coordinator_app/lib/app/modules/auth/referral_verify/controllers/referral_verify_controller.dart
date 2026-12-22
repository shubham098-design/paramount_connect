import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/storage/registration_flow_store.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../routes/app_routes.dart';

class ReferralVerifyController extends GetxController {
  final formKey = GlobalKey<FormState>();
  final referralCode = TextEditingController();
  final isLoading = false.obs;
  final isLoadingStatus = true.obs;
  final registrationStatus = ''.obs;
  final statusErrorMessage = ''.obs;
  String registrationToken = '';
  String userId = '';

  bool get canEnterReferralCode =>
      registrationStatus.value == 'referral_sent' ||
      (statusErrorMessage.value.isNotEmpty && registrationToken.isNotEmpty);

  @override
  void onInit() {
    super.onInit();
    final arguments = Get.arguments;
    if (arguments is Map && arguments['registrationToken'] is String) {
      registrationToken = arguments['registrationToken'] as String;
    }
    if (arguments is Map && arguments['userId'] is String) {
      userId = arguments['userId'] as String;
    }
    if (registrationToken.isEmpty) {
      unawaited(_restorePendingRegistration());
    } else {
      unawaited(refreshStatus());
    }
  }

  Future<void> _restorePendingRegistration() async {
    final pending = await RegistrationFlowStore.loadPendingRegistration();
    if (pending == null) {
      statusErrorMessage.value =
          'No saved registration was found. Please sign up again.';
      isLoadingStatus.value = false;
      return;
    }
    registrationToken = pending['registrationToken']!;
    userId = pending['userId']!;
    await refreshStatus();
  }

  Future<void> refreshStatus() async {
    if (registrationToken.isEmpty) {
      statusErrorMessage.value =
          'Registration session is missing. Please sign up again.';
      isLoadingStatus.value = false;
      return;
    }
    isLoadingStatus.value = true;
    statusErrorMessage.value = '';
    try {
      final token = Uri.encodeQueryComponent(registrationToken);
      final data = await ApiHelper.get(
        'auth/register/status?registrationToken=$token',
      );
      final status = data['status'];
      if (status is! String ||
          !const {
            'pending_referral',
            'referral_sent',
            'active',
          }.contains(status)) {
        throw const ApiException(
          'The server returned an invalid registration status',
        );
      }
      registrationStatus.value = status;
    } on ApiException catch (error) {
      statusErrorMessage.value = error.message;
    } finally {
      isLoadingStatus.value = false;
    }
  }

  Future<void> verify() async {
    if (!canEnterReferralCode || !(formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (registrationToken.isEmpty) {
      AppFeedback.error(
        'Registration session is missing. Please sign up again.',
      );
      return;
    }
    isLoading.value = true;
    try {
      final data = await ApiHelper.post(
        'auth/register/complete',
        body: {
          'registrationToken': registrationToken,
          'referralCode': referralCode.text.trim(),
        },
      );
      await ApiHelper.saveTokens(data);
      await RegistrationFlowStore.clearPendingRegistration();
      await RegistrationFlowStore.clearDraft();
      AppFeedback.success('Coordinator account created');
      Get.offAllNamed(AppRoutes.coordinatorDashboard);
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> continueToSignIn() async {
    await RegistrationFlowStore.clearPendingRegistration();
    Get.offAllNamed(AppRoutes.login);
  }

  @override
  void onClose() {
    referralCode.dispose();
    super.onClose();
  }
}
