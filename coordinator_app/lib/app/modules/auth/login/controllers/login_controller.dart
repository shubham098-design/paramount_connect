import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../routes/app_routes.dart';

class LoginController extends GetxController {
  final formKey = GlobalKey<FormState>();
  final userId = TextEditingController();
  final password = TextEditingController();
  final obscure = true.obs;
  final isLoading = false.obs;

  Future<void> signIn() async {
    if (!formKey.currentState!.validate()) return;
    isLoading.value = true;
    try {
      final data = await ApiHelper.post(
        'auth/login',
        body: {
          'identifier': userId.text.trim(),
          'password': password.text,
          'role': 'coordinator',
        },
      );
      await ApiHelper.saveTokens(data);
      Get.offAllNamed(AppRoutes.coordinatorDashboard);
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    userId.dispose();
    password.dispose();
    super.onClose();
  }
}
