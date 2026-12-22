import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_back_header.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../controllers/referral_verify_controller.dart';

class ReferralVerifyView extends GetView<ReferralVerifyController> {
  const ReferralVerifyView({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Obx(
        () => Scaffold(
          body: SafeArea(
            child: Form(
              key: controller.formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const AppBackHeader(
                    'Referral Verification',
                    subtitle: 'Application submitted',
                    showBackButton: false,
                  ),
                  const SizedBox(height: 24),
                  if (controller.userId.isNotEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your generated login ID',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            SelectableText(
                              controller.userId,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Save this ID. You can also sign in using your mobile number.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (controller.userId.isNotEmpty) const SizedBox(height: 16),
                  if (controller.isLoadingStatus.value)
                    const Center(child: CircularProgressIndicator())
                  else if (controller.statusErrorMessage.value.isNotEmpty)
                    _statusError()
                  else if (controller.registrationStatus.value ==
                      'pending_referral')
                    _waitingForReferral()
                  else if (controller.registrationStatus.value ==
                      'referral_sent')
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Your referral code has been emailed. Check your registered email inbox.',
                      ),
                    )
                  else if (controller.registrationStatus.value == 'active')
                    _accountAlreadyActive(),
                  if (controller.canEnterReferralCode) ...[
                    AppTextField(
                      label: 'Referral Code',
                      hint: 'PESI-DEL-0001',
                      controller: controller.referralCode,
                      validator: (value) =>
                          Validators.requiredText(value, 'Referral code'),
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      label: 'Verify & Create Account',
                      loading: controller.isLoading.value,
                      onPressed: controller.verify,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusError() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          controller.statusErrorMessage.value,
          style: const TextStyle(color: Colors.red),
        ),
        TextButton.icon(
          onPressed: controller.refreshStatus,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh status'),
        ),
      ],
    );
  }

  Widget _waitingForReferral() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your application is saved. The admin has not issued a referral code yet. '
          'You can close the app; this screen will reopen when you return.',
        ),
        TextButton.icon(
          onPressed: controller.refreshStatus,
          icon: const Icon(Icons.refresh),
          label: const Text('Check again'),
        ),
      ],
    );
  }

  Widget _accountAlreadyActive() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your coordinator account is already active. Sign in with your generated ID or mobile number.',
        ),
        const SizedBox(height: 16),
        AppButton(
          label: 'Continue to Sign In',
          onPressed: controller.continueToSignIn,
        ),
      ],
    );
  }
}

