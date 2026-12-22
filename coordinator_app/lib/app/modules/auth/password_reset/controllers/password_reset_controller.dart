import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/utils/helpers.dart';

class PasswordResetController extends GetxController {
  PasswordResetController({required this.role});

  final String role;
  final emailFormKey = GlobalKey<FormState>();
  final resetFormKey = GlobalKey<FormState>();
  final email = TextEditingController();
  final otp = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();
  final otpSent = false.obs;
  final isLoading = false.obs;
  final obscurePassword = true.obs;
  final obscureConfirmPassword = true.obs;

  String get accountTypeLabel =>
      role == 'coordinator' ? 'coordinator' : 'client';

  Future<void> requestResetCode({bool validateEmail = true}) async {
    if (isLoading.value ||
        (validateEmail && !emailFormKey.currentState!.validate())) {
      return;
    }
    isLoading.value = true;
    try {
      await ApiHelper.post(
        'auth/password-reset/request',
        body: {'email': email.text.trim(), 'role': role},
      );
      otpSent.value = true;
      AppFeedback.success(
        'If an account matches that email, a reset code has been sent.',
      );
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> completePasswordReset() async {
    if (isLoading.value || !resetFormKey.currentState!.validate()) return;
    isLoading.value = true;
    var navigatedBack = false;
    try {
      await ApiHelper.post(
        'auth/password-reset/complete',
        body: {
          'email': email.text.trim(),
          'role': role,
          'otp': otp.text.trim(),
          'newPassword': newPassword.text,
        },
      );
      isLoading.value = false;
      Get.back();
      navigatedBack = true;
      AppFeedback.success('Password reset. Sign in with your new password.');
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      if (!navigatedBack) isLoading.value = false;
    }
  }

  void editEmail() {
    otpSent.value = false;
    otp.clear();
    newPassword.clear();
    confirmPassword.clear();
  }

  @override
  void onClose() {
    email.dispose();
    otp.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.onClose();
  }
}
