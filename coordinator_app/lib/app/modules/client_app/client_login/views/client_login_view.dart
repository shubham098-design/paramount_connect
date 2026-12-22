import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../routes/app_routes.dart';
import '../controllers/client_login_controller.dart';

class ClientLoginView extends GetView<ClientLoginController> {
  const ClientLoginView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Obx(
                () => IconButton(
                  onPressed: controller.mustChangePassword.value
                      ? controller.signOut
                      : () => Get.offAllNamed(AppRoutes.roleSelect),
                  icon: const Icon(Icons.arrow_back_ios_new),
                  tooltip: controller.mustChangePassword.value
                      ? 'Sign out'
                      : 'Change role',
                ),
              ),
            ),
            const Text(
              'PESI Client',
              style: TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Obx(
              () => Text(
                controller.mustChangePassword.value
                    ? 'Set a new password'
                    : 'Client Login',
                style: AppTextStyles.title,
              ),
            ),
            const SizedBox(height: 8),
            Obx(
              () => Text(
                controller.mustChangePassword.value
                    ? 'For your security, create a new password before continuing.'
                    : 'Sign in with the mobile number or User ID linked to your client account.',
                style: AppTextStyles.subtitle,
              ),
            ),
            const SizedBox(height: 28),
            Obx(
              () => controller.mustChangePassword.value
                  ? _passwordChangeForm()
                  : _loginForm(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loginForm() {
    return Form(
      key: controller.loginFormKey,
      child: Column(
        children: [
          AppTextField(
            label: 'Mobile number',
            hint: '+91 1234567890',
            controller: controller.userId,
            validator: (value) => Validators.requiredText(value, 'User ID'),
          ),
          const SizedBox(height: 16),
          Obx(
            () => AppTextField(
              label: 'Password',
              controller: controller.password,
              obscure: controller.obscure.value,
              onObscureChanged: (value) => controller.obscure.value = value,
              validator: Validators.password,
            ),
          ),
          const SizedBox(height: 24),
          Obx(
            () => SizedBox(
              width: double.infinity,
              child: AppButton(
                label: 'Sign In',
                loading: controller.isLoading.value,
                onPressed: controller.isLoading.value
                    ? null
                    : controller.signIn,
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () =>
                Get.toNamed(AppRoutes.passwordReset, arguments: 'client'),
            child: const Text('Forgot password?'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Get.toNamed(AppRoutes.clientRegistration),
            child: Text.rich(
              TextSpan(
                text: 'New to PESI? ',
                style: TextStyle(color: AppColors.muted),
                children: const [
                  TextSpan(
                    text: 'Create an account',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _passwordChangeForm() {
    return Form(
      key: controller.passwordChangeFormKey,
      child: Column(
        children: [
          AppTextField(
            label: 'New password',
            controller: controller.newPassword,
            obscure: controller.obscureNewPassword.value,
            onObscureChanged: (value) =>
                controller.obscureNewPassword.value = value,
            validator: Validators.password,
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Confirm new password',
            controller: controller.confirmPassword,
            obscure: controller.obscureConfirmPassword.value,
            onObscureChanged: (value) =>
                controller.obscureConfirmPassword.value = value,
            validator: (value) {
              final requiredError = Validators.password(value);
              if (requiredError != null) return requiredError;
              if (value != controller.newPassword.text) {
                return 'Passwords do not match';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          Obx(
            () => AppButton(
              label: 'Update Password',
              loading: controller.isLoading.value,
              onPressed: controller.isLoading.value
                  ? null
                  : controller.changeTemporaryPassword,
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: controller.signOut,
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}
