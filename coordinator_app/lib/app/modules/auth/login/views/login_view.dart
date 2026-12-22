import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../routes/app_routes.dart';
import '../controllers/login_controller.dart';

class LoginView extends GetView<LoginController> {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 24,
              ),
              child: Theme(
                data: Theme.of(context).copyWith(
                  inputDecorationTheme: Theme.of(context).inputDecorationTheme
                      .copyWith(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                      ),
                ),
                child: Form(
                  key: controller.formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          onPressed: () =>
                              Get.offAllNamed(AppRoutes.roleSelect),
                          icon: const Icon(Icons.arrow_back_ios_new, size: 17),
                          tooltip: 'Back to role selection',
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.navy,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'P',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Coordinator login',
                        style: AppTextStyles.title.copyWith(fontSize: 19),
                      ),
                      Text(
                        'Sign in with your user ID and password.',
                        style: AppTextStyles.subtitle.copyWith(fontSize: 10),
                      ),
                      const SizedBox(height: 18),
                      AppTextField(
                        label: 'User ID',
                        hint: 'Coordinator ID or mobile number',
                        controller: controller.userId,
                        prefixIcon: const Icon(Icons.person_outline, size: 17),
                        validator: (value) =>
                            Validators.requiredText(value, 'User ID'),
                      ),
                      const SizedBox(height: 10),
                      Obx(
                        () => AppTextField(
                          label: 'Password',
                          hint: 'Enter your password',
                          controller: controller.password,
                          prefixIcon: const Icon(Icons.lock_outline, size: 17),
                          obscure: controller.obscure.value,
                          onObscureChanged: (value) =>
                              controller.obscure.value = value,
                          validator: Validators.password,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: _openPasswordReset,
                          child: const Text('Forgot password?'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Obx(
                          () => SizedBox(
                            width: double.infinity,
                            child: AppButton(
                              label: 'Login',
                              loading: controller.isLoading.value,
                              onPressed: controller.signIn,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => Get.toNamed(AppRoutes.registration),
                          child: Text.rich(
                            TextSpan(
                              text: 'New coordinator? ',
                              style: TextStyle(color: AppColors.muted),
                              children: [
                                TextSpan(
                                  text: 'Sign up',
                                  style: TextStyle(
                                    color: AppColors.navy,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openPasswordReset() =>
Get.toNamed(AppRoutes.passwordReset, arguments: 'coordinator');



}
