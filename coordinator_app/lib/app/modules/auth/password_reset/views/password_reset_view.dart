import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../controllers/password_reset_controller.dart';

class PasswordResetView extends GetView<PasswordResetController> {
  const PasswordResetView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Text(
              'Reset your ${controller.accountTypeLabel} password',
              style: AppTextStyles.title,
            ),
            const SizedBox(height: 8),
            Text(
              'We will email a one-time code to the email address linked to your account.',
              style: AppTextStyles.subtitle,
            ),
            const SizedBox(height: 24),
            Obx(() => controller.otpSent.value ? _resetForm() : _emailForm()),
          ],
        ),
      ),
    );
  }

  Widget _emailForm() {
    return Form(
      key: controller.emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Email address',
            hint: 'Enter the email linked to your account',
            controller: controller.email,
            keyboardType: TextInputType.emailAddress,
            prefixIcon: const Icon(Icons.email_outlined),
            validator: Validators.email,
          ),
          const SizedBox(height: 20),
          Obx(
            () => AppButton(
              label: 'Send OTP',
              loading: controller.isLoading.value,
              onPressed: controller.isLoading.value
                  ? null
                  : controller.requestResetCode,
            ),
          ),
        ],
      ),
    );
  }

  Widget _resetForm() {
    return Form(
      key: controller.resetFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'If an account exists for ${controller.email.text.trim()}, a six-digit code has been sent.',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Email verification code',
            hint: 'Enter the six-digit OTP',
            controller: controller.otp,
            keyboardType: TextInputType.number,
            prefixIcon: const Icon(Icons.verified_user_outlined),
            validator: (value) =>
                value != null && RegExp(r'^\d{6}$').hasMatch(value.trim())
                ? null
                : 'Enter the six-digit code',
          ),
          const SizedBox(height: 16),
          Obx(
            () => AppTextField(
              label: 'New password',
              controller: controller.newPassword,
              obscure: controller.obscurePassword.value,
              onObscureChanged: (value) =>
                  controller.obscurePassword.value = value,
              validator: Validators.password,
            ),
          ),
          const SizedBox(height: 16),
          Obx(
            () => AppTextField(
              label: 'Confirm new password',
              controller: controller.confirmPassword,
              obscure: controller.obscureConfirmPassword.value,
              onObscureChanged: (value) =>
                  controller.obscureConfirmPassword.value = value,
              validator: (value) {
                final error = Validators.password(value);
                if (error != null) return error;
                return value == controller.newPassword.text
                    ? null
                    : 'Passwords do not match';
              },
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: controller.isLoading.value
                    ? null
                    : controller.editEmail,
                child: const Text('Change email'),
              ),
              TextButton(
                onPressed: controller.isLoading.value
                    ? null
                    : () => controller.requestResetCode(validateEmail: false),
                child: const Text('Resend OTP'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Obx(
            () => AppButton(
              label: 'Set new password',
              loading: controller.isLoading.value,
              onPressed: controller.isLoading.value
                  ? null
                  : controller.completePasswordReset,
            ),
          ),
        ],
      ),
    );
  }
}
