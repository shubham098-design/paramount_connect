import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_back_header.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../controllers/client_form_controller.dart';

class ClientFormView extends GetView<ClientFormController> {
  const ClientFormView({super.key});

  @override
  Widget build(BuildContext context) {
    final isEdit = controller.editing != null;
    return Obx(
      () => Scaffold(
        body: SafeArea(
          child: Theme(
            data: Theme.of(context).copyWith(
              inputDecorationTheme: Theme.of(context).inputDecorationTheme
                  .copyWith(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
            ),
            child: Form(
              key: controller.formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                children: [
                  AppBackHeader(isEdit ? 'Edit Client' : 'Add client'),
                  const SizedBox(height: 4),
                  const Text(
                    '* Required fields',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    label: 'Client Name *',
                    controller: controller.name,
                    validator: (value) =>
                        Validators.requiredText(value, 'Client name'),
                  ),
                  const SizedBox(height: 9),
                  AppTextField(
                    label: 'City *',
                    controller: controller.city,
                    validator: (value) =>
                        Validators.requiredText(value, 'City'),
                  ),
                  const SizedBox(height: 9),
                  AppTextField(
                    label: 'Proposal city *',
                    controller: controller.proposalCity,
                    validator: (value) =>
                        Validators.requiredText(value, 'Proposal city'),
                  ),
                  const SizedBox(height: 9),
                  AppTextField(
                    label: 'Mobile *',
                    hint: '10-digit mobile number',
                    controller: controller.mobile,
                    keyboardType: TextInputType.phone,
                    validator: Validators.requiredMobile,
                  ),
                  const SizedBox(height: 9),
                  AppTextField(
                    label: 'Email *',
                    controller: controller.email,
                    keyboardType: TextInputType.emailAddress,
                    validator: Validators.email,
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'Proposal state / union territory *',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                  const SizedBox(height: 5),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue:
                        controller.proposalLocations.contains(
                          controller.proposalLocation.value,
                        )
                        ? controller.proposalLocation.value
                        : null,
                    hint: const Text(
                      'Select state or union territory',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    validator: (value) =>
                        value == null ? 'Select a proposal location' : null,
                    items: controller.proposalLocations
                        .map(
                          (location) => DropdownMenuItem(
                            value: location,
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        controller.proposalLocation.value = value ?? '',
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    label: 'Proposal type *',
                    hint: 'Enter proposal type',
                    controller: controller.proposalType,
                    validator: (value) =>
                        Validators.requiredText(value, 'Proposal type'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Gender (optional)',
                    style: AppTextStyles.section.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: ['Male', 'Female'].map((value) {
                      return ChoiceChip(
                        label: Text(value),
                        selected: controller.gender.contains(value),
                        onSelected: (_) => controller.selectGender(value),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: controller.privacy.value,
                    onChanged: (value) =>
                        controller.privacy.value = value ?? false,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      'Contact privacy (optional) – Restrict access outside your coordinator account',
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: const Text(
                      'Your coordinator account can always view saved mobile and email.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    label: isEdit ? 'Save client changes' : 'Save client',
                    loading: controller.isLoading.value,
                    onPressed: controller.isLoading.value
                        ? null
                        : controller.save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
