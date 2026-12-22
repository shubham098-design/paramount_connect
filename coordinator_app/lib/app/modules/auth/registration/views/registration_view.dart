import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../controllers/registration_controller.dart';

class RegistrationView extends GetView<RegistrationController> {
  const RegistrationView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final step = controller.currentStep.value;
      return Scaffold(
        body: SafeArea(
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
              key: step == 0
                  ? controller.personalFormKey
                  : controller.accountFormKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: step == 0
                          ? () => Get.back()
                          : controller.previousStep,
                      icon: const Icon(Icons.arrow_back_ios_new, size: 16),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Back',
                    ),
                    const Expanded(
                      child: Center(
                        child: Text(
                          'Create account',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 8),
                  child: Text(
                    'Step ${step + 1} of 2 · '
                    '${step == 0 ? 'Personal information' : 'Address & account'}',
                    style: AppTextStyles.subtitle.copyWith(fontSize: 9),
                  ),
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (step + 1) / 2,
                    minHeight: 3,
                  ),
                ),
                const SizedBox(height: 12),
                if (step == 0) ..._personalInformationFields(context),
                if (step == 1) ..._addressAndAccountFields(),
                if (controller.passwordNeedsReentry.value && step == 1) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'For your security, enter your password again to continue.',
                    style: TextStyle(color: AppColors.amber),
                  ),
                ],
                if (step == 1) ...[
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: controller.registrationDataConsent.value,
                    onChanged: (value) =>
                        controller.registrationDataConsent.value =
                            value ?? false,
                    title: const Text(
                      'I agree to share contacts and current location',
                    ),
                    subtitle: const Text(
                      'Contact names, phone numbers and your current location are saved with your registration.',
                    ),
                  ),
                ],
                if (controller.draftErrorMessage.value.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    controller.draftErrorMessage.value,
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
                const SizedBox(height: 14),
                if (step == 0)
                  AppButton(label: 'Next', onPressed: controller.nextStep)
                else
                  Obx(
                    () => AppButton(
                      label: 'Submit Registration',
                      loading: controller.isLoading.value,
                      onPressed: controller.register,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  List<Widget> _personalInformationFields(BuildContext context) => [
    Text(
      'Personal information',
      style: AppTextStyles.section.copyWith(fontSize: 14),
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Applicant Name *',
      controller: controller.name,
      validator: (v) => Validators.requiredText(v, 'Applicant name'),
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Father Name *',
      controller: controller.fatherName,
      validator: (v) => Validators.requiredText(v, 'Father name', 2),
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Date of Birth *',
      controller: controller.dateOfBirth,
      readOnly: true,
      onTap: () => controller.selectDateOfBirth(context),
      suffixIcon: const Icon(Icons.calendar_today_outlined),
      validator: (v) => Validators.requiredText(v, 'Date of birth'),
    ),
    const SizedBox(height: 8),
    Text('Gender *', style: AppTextStyles.section),
    const SizedBox(height: 5),
    Obx(
      () => DropdownButtonFormField<String>(
        initialValue: controller.gender.value,
        decoration: InputDecoration(
          filled: true,
          fillColor: AppColors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.border),
          ),
        ),
        items: const [
          DropdownMenuItem(value: 'Male', child: Text('Male')),
          DropdownMenuItem(value: 'Female', child: Text('Female')),
          DropdownMenuItem(value: 'Transgender', child: Text('Transgender')),
        ],
        onChanged: controller.setGender,
        validator: (value) => value == null ? 'Gender is required' : null,
      ),
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Marital Status (Optional)',
      controller: controller.maritalStatus,
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Blood Group (Optional)',
      controller: controller.bloodGroup,
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Mobile Number *',
      keyboardType: TextInputType.phone,
      controller: controller.mobile,
      validator: Validators.mobile,
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Emergency Contact Number *',
      keyboardType: TextInputType.phone,
      controller: controller.emergencyContactNumber,
      validator: Validators.mobile,
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Email ID *',
      keyboardType: TextInputType.emailAddress,
      controller: controller.email,
      validator: Validators.email,
    ),
  ];

  List<Widget> _addressAndAccountFields() => [
    Text(
      'Address & account',
      style: AppTextStyles.section.copyWith(fontSize: 14),
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Permanent Address *',
      controller: controller.permanentAddress,
      keyboardType: TextInputType.streetAddress,
      maxLines: 3,
      validator: (v) => Validators.requiredText(v, 'Permanent address', 5),
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'Communication Address *',
      controller: controller.communicationAddress,
      keyboardType: TextInputType.streetAddress,
      maxLines: 3,
      validator: (v) => Validators.requiredText(v, 'Communication address', 5),
    ),
    const SizedBox(height: 8),
    AppTextField(
      label: 'City *',
      controller: controller.city,
      validator: (v) => Validators.requiredText(v, 'City', 2),
    ),
    const SizedBox(height: 10),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('Operating States *', style: AppTextStyles.section),
        Obx(
          () => Text(
            '${controller.selectedStates.length} of '
            '${controller.maxOperatingStates.value} selected',
            style: AppTextStyles.subtitle,
          ),
        ),
      ],
    ),
    const SizedBox(height: 6),
    Obx(() {
      if (controller.isLoadingStates.value) {
        return const Center(child: CircularProgressIndicator());
      }
      if (controller.statesErrorMessage.value.isNotEmpty) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.statesErrorMessage.value,
              style: const TextStyle(color: Colors.red),
            ),
            TextButton.icon(
              onPressed: controller.loadOperatingStates,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        );
      }
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: controller.states.map((state) {
          final selected = controller.selectedStates.contains(state);
          return ChoiceChip(
            label: Text(state),
            selected: selected,
            onSelected: (_) => controller.toggleState(state),
            selectedColor: AppColors.navy.withValues(alpha: .15),
          );
        }).toList(),
      );
    }),
    const SizedBox(height: 8),
    Obx(
      () => AppTextField(
        label: 'Create Password *',
        controller: controller.password,
        obscure: controller.obscure.value,
        onObscureChanged: (v) => controller.obscure.value = v,
        validator: Validators.password,
      ),
    ),
  ];
}
