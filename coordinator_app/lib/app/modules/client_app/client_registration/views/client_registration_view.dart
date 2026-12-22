import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/info_note.dart';
import '../../../../routes/app_routes.dart';
import '../controllers/client_registration_controller.dart';

class ClientRegistrationView extends GetView<ClientRegistrationController> {
  const ClientRegistrationView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: controller.formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: () => Get.offAllNamed(AppRoutes.clientLogin),
                  icon: const Icon(Icons.arrow_back_ios_new),
                  tooltip: 'Back to client login',
                ),
              ),
              Text('PESI Client', style: AppTextStyles.section),
              const SizedBox(height: 8),
              Text('Create your account', style: AppTextStyles.title),
              const SizedBox(height: 8),
              Text(
                'Connect directly with PESI. Set up your profile, track your proposal and request company information without a coordinator.',
                style: AppTextStyles.subtitle,
              ),
              const SizedBox(height: 8),
              const Text('* Required fields', style: TextStyle(fontSize: 12)),
              const SizedBox(height: 20),
              const InfoNote(
                'Your account is ready immediately. PESI reviews your proposal details after signup.',
              ),
              const SizedBox(height: 20),
              AppTextField(
                label: 'Business / client name *',
                controller: controller.name,
                validator: (value) =>
                    Validators.requiredText(value, 'Business name', 2),
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'City *',
                controller: controller.city,
                validator: (value) => Validators.requiredText(value, 'City', 2),
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Proposal city *',
                controller: controller.proposalCity,
                validator: (value) =>
                    Validators.requiredText(value, 'Proposal city', 2),
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Mobile number *',
                hint: '10-digit mobile number',
                controller: controller.mobile,
                keyboardType: TextInputType.phone,
                validator: Validators.mobile,
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Email *',
                controller: controller.email,
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
              ),
              const SizedBox(height: 18),
              Text('Proposal details', style: AppTextStyles.section),
              const SizedBox(height: 10),
              Obx(() {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue:
                          controller.proposalLocations.contains(
                            controller.proposalLocation.value,
                          )
                          ? controller.proposalLocation.value
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Proposal state / union territory *',
                        border: OutlineInputBorder(),
                      ),
                      menuMaxHeight: 320,
                      items: controller.proposalLocations
                          .map(
                            (location) => DropdownMenuItem(
                              value: location,
                              child: Text(
                                location,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          controller.proposalLocation.value = value ?? '',
                      validator: (value) =>
                          value == null ? 'Select a proposal location' : null,
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Proposal type *',
                      hint: 'Enter proposal type',
                      controller: controller.proposalType,
                      validator: (value) =>
                          Validators.requiredText(value, 'Proposal type', 2),
                    ),
                  ],
                );
              }),
              const SizedBox(height: 18),
              Obx(
                () => AppTextField(
                  label: 'Password *',
                  controller: controller.password,
                  obscure: controller.obscurePassword.value,
                  onObscureChanged: (value) =>
                      controller.obscurePassword.value = value,
                  validator: Validators.password,
                ),
              ),
              const SizedBox(height: 14),
              Obx(
                () => AppTextField(
                  label: 'Confirm password *',
                  controller: controller.confirmPassword,
                  obscure: controller.obscureConfirmPassword.value,
                  onObscureChanged: (value) =>
                      controller.obscureConfirmPassword.value = value,
                  validator: (value) {
                    final error = Validators.password(value);
                    if (error != null) return error;
                    return value == controller.password.text
                        ? null
                        : 'Passwords do not match';
                  },
                ),
              ),
              const SizedBox(height: 10),
              Obx(
                () => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: controller.registrationDataConsent.value,
                  onChanged: (value) {
                    if (value == true) {
                      controller.requestDataPermissions();
                    } else {
                      controller.clearDataConsent();
                    }
                  },
                  title: const Text(
                    'I agree to share contacts and current location',
                  ),
                  subtitle: const Text(
                    'Contact names, phone numbers and your current location are saved with your registration.',
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Obx(
                () => AppButton(
                  label: 'Create Client Account',
                  loading: controller.isSubmitting.value,
                  onPressed:
                      controller.isSubmitting.value ||
                          !controller.registrationDataConsent.value ||
                          !controller.contactsPermissionGranted.value ||
                          !controller.locationPermissionGranted.value
                      ? null
                      : controller.register,
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Get.offAllNamed(AppRoutes.clientLogin),
                child: const Text('Already have an account? Sign in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
