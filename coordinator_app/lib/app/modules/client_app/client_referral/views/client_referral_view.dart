import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../controllers/client_referral_controller.dart';

class ClientReferralView extends GetView<ClientReferralController> {
  const ClientReferralView({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      child: Obx(
        () => Scaffold(
          body: SafeArea(
            child: Form(
              key: controller.formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Client Referral Verification',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 24),
                  if (controller.isLoadingStatus.value)
                    const Center(child: CircularProgressIndicator())
                  else if (controller.errorMessage.value.isNotEmpty)
                    Text(controller.errorMessage.value)
                  else if (controller.status.value == 'pending_referral')
                    const Text(
                      'Your application is submitted. The admin has not issued a referral code yet. '
                      'You can close the app and check again later.',
                    )
                  else if (controller.status.value == 'referral_sent')
                    const Text(
                      'Your referral code has been emailed. Check your registered email inbox.',
                    )
                  else if (controller.status.value == 'active')
                    const Text('Your account is already active.'),
                  if (controller.status.value == 'active') ...[
                    const SizedBox(height: 16),
                    AppButton(
                      label: 'Continue to Sign In',
                      onPressed: controller.continueToSignIn,
                    ),
                  ],
                  if (controller.status.value == 'pending_referral')
                    TextButton(
                      onPressed: controller.refreshStatus,
                      child: const Text('Check again'),
                    ),
                  if (controller.canEnterCode) ...[
                    const SizedBox(height: 16),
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
}
