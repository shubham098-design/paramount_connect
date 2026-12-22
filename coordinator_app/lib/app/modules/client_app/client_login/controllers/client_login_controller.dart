import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../routes/app_routes.dart';

class ClientLoginController extends GetxController {
  final loginFormKey = GlobalKey<FormState>();
  final passwordChangeFormKey = GlobalKey<FormState>();
  final userId = TextEditingController();
  final password = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();
  final obscure = true.obs;
  final obscureNewPassword = true.obs;
  final obscureConfirmPassword = true.obs;
  final mustChangePassword = false.obs;
  final isLoading = false.obs;

  Future<void> signIn() async {
    if (isLoading.value || !loginFormKey.currentState!.validate()) return;
    isLoading.value = true;
    try {
      final data = await ApiHelper.post(
        'auth/login',
        body: {
          'identifier': userId.text.trim(),
          'password': password.text,
          'role': 'client',
        },
      );
      await ApiHelper.saveTokens(data);
      if (data['mustChangePassword'] == true) {
        mustChangePassword.value = true;
      } else {
        Get.offAllNamed(AppRoutes.clientHome);
      }
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> changeTemporaryPassword() async {
    if (isLoading.value || !passwordChangeFormKey.currentState!.validate()) {
      return;
    }
    isLoading.value = true;
    try {
      await ApiHelper.post(
        'auth/change-password',
        body: {
          'currentPassword': password.text,
          'newPassword': newPassword.text,
        },
      );
      await ApiHelper.clearTokens();
      password.text = newPassword.text;
      newPassword.clear();
      confirmPassword.clear();
      mustChangePassword.value = false;
      AppFeedback.success('Password changed. Sign in with your new password.');
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> signOut() async {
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
  }

  @override
  void onClose() {
    userId.dispose();
    password.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.onClose();
  }
}
