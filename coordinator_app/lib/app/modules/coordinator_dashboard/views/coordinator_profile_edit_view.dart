import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../widgets/profile_avatar.dart';
import '../../../data/models/coordinator_model.dart';
import '../controllers/coordinator_dashboard_controller.dart';

class CoordinatorProfileEditView extends StatefulWidget {
  final CoordinatorModel coordinator;

  const CoordinatorProfileEditView({super.key, required this.coordinator});

  @override
  State<CoordinatorProfileEditView> createState() =>
      _CoordinatorProfileEditViewState();
}

class _CoordinatorProfileEditViewState
    extends State<CoordinatorProfileEditView> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _fatherName = TextEditingController();
  final _dateOfBirth = TextEditingController();
  final _maritalStatus = TextEditingController();
  final _bloodGroup = TextEditingController();
  final _emergencyContact = TextEditingController();
  final _permanentAddress = TextEditingController();
  final _communicationAddress = TextEditingController();
  final _city = TextEditingController();
  final _selectedStates = <String>{}.obs;
  final _coordinatorController = Get.find<CoordinatorDashboardController>();
  String? _gender;

  @override
  void initState() {
    super.initState();
    final coordinator = widget.coordinator;
    _name.text = _editableValue(coordinator.name);
    _fatherName.text = _editableValue(coordinator.fatherName);
    _dateOfBirth.text = _editableValue(coordinator.dateOfBirth);
    _maritalStatus.text = coordinator.maritalStatus == 'Not provided'
        ? ''
        : coordinator.maritalStatus;
    _bloodGroup.text = coordinator.bloodGroup == 'Not provided'
        ? ''
        : coordinator.bloodGroup;
    _emergencyContact.text = _editableValue(coordinator.emergencyContactNumber);
    _permanentAddress.text = _editableValue(coordinator.permanentAddress);
    _communicationAddress.text = _editableValue(
      coordinator.communicationAddress,
    );
    _city.text = _editableValue(coordinator.city);
    _gender =
        const ['Male', 'Female', 'Transgender'].contains(coordinator.gender)
        ? coordinator.gender
        : null;
    _selectedStates.addAll(coordinator.approvedStates);
    unawaited(_loadStateOptions());
  }

  Future<void> _loadStateOptions() async {
    await _coordinatorController.loadProfileEditOptions();
    if (!mounted ||
        _coordinatorController.profileOptionsErrorMessage.value.isNotEmpty) {
      return;
    }
    _selectedStates.removeWhere(
      (state) => !_coordinatorController.profileStateOptions.contains(state),
    );
  }

  String _editableValue(String value) => value == '-' ? '' : value;

  @override
  void dispose() {
    _name.dispose();
    _fatherName.dispose();
    _dateOfBirth.dispose();
    _maritalStatus.dispose();
    _bloodGroup.dispose();
    _emergencyContact.dispose();
    _permanentAddress.dispose();
    _communicationAddress.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _selectDateOfBirth() async {
    final today = DateTime.now();
    final savedDate = DateTime.tryParse(_dateOfBirth.text);
    final initialDate = savedDate != null && !savedDate.isAfter(today)
        ? savedDate
        : DateTime(today.year - 25, today.month, today.day);
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: today,
    );
    if (date == null) return;
    _dateOfBirth.text =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedStates.isEmpty) {
      Get.snackbar('Operating states', 'Select at least one operating state');
      return;
    }
    final saved = await _coordinatorController.updateCoordinatorProfile({
      'fullName': _name.text.trim(),
      'fatherName': _fatherName.text.trim(),
      'dateOfBirth': _dateOfBirth.text.trim(),
      'gender': _gender,
      'maritalStatus': _maritalStatus.text.trim(),
      'bloodGroup': _bloodGroup.text.trim(),
      'emergencyContactNumber': _emergencyContact.text.trim(),
      'permanentAddress': _permanentAddress.text.trim(),
      'communicationAddress': _communicationAddress.text.trim(),
      'city': _city.text.trim(),
      'operatingStates': _selectedStates.toList(),
    });
    if (saved && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Get.back(),
                    icon: const Icon(Icons.arrow_back_ios_new, size: 19),
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Edit profile',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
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
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    children: [
                    Obx(
                      () => Center(
                        child: ProfileAvatar(
                          image: _coordinatorController.profileImage.value,
                          name: widget.coordinator.name,
                          size: 56,
                          heroTag: 'coordinator-edit-profile-avatar',
                          isLoading: _coordinatorController
                              .isProcessingProfileImage
                              .value,
                          showCameraBadge: false,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Obx(
                      () => Center(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed:
                              _coordinatorController
                                  .isProcessingProfileImage
                                  .value
                              ? null
                              : _coordinatorController.pickProfilePhoto,
                          child: const Text(
                            'Change photo',
                            style: TextStyle(
                              decoration: TextDecoration.underline,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    _SectionHeading('Personal information'),
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'Full name *',
                      controller: _name,
                      validator: (value) =>
                          Validators.requiredText(value, 'Full name', 2),
                    ),
                    const SizedBox(height: 8),
                    _ReadOnlyField(
                      label: 'Mobile',
                      value: widget.coordinator.mobile,
                    ),
                    const SizedBox(height: 8),
                    _ReadOnlyField(
                      label: 'Email',
                      value: widget.coordinator.email,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'Blood group',
                            controller: _bloodGroup,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: AppTextField(
                            label: 'Marital status',
                            controller: _maritalStatus,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _SectionHeading('Registration details'),
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'Father name *',
                      controller: _fatherName,
                      validator: (value) =>
                          Validators.requiredText(value, 'Father name', 2),
                    ),
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'Date of birth *',
                      controller: _dateOfBirth,
                      readOnly: true,
                      onTap: _selectDateOfBirth,
                      suffixIcon: const Icon(Icons.calendar_today_outlined),
                      validator: (value) {
                        final required = Validators.requiredText(
                          value,
                          'Date of birth',
                        );
                        if (required != null) return required;
                        return DateTime.tryParse(value!.trim()) == null
                            ? 'Choose a valid date'
                            : null;
                      },
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _gender,
                      decoration: const InputDecoration(labelText: 'Gender *'),
                      items: const [
                        DropdownMenuItem(value: 'Male', child: Text('Male')),
                        DropdownMenuItem(
                          value: 'Female',
                          child: Text('Female'),
                        ),
                        DropdownMenuItem(
                          value: 'Transgender',
                          child: Text('Transgender'),
                        ),
                      ],
                      onChanged: (value) => setState(() => _gender = value),
                      validator: (value) =>
                          value == null ? 'Gender is required' : null,
                    ),
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'Emergency contact number *',
                      controller: _emergencyContact,
                      keyboardType: TextInputType.phone,
                      validator: Validators.mobile,
                    ),
                    const SizedBox(height: 12),
                    _SectionHeading('Addresses'),
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'Permanent address *',
                      controller: _permanentAddress,
                      maxLines: 3,
                      validator: (value) => Validators.requiredText(
                        value,
                        'Permanent address',
                        5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'Communication address *',
                      controller: _communicationAddress,
                      maxLines: 3,
                      validator: (value) => Validators.requiredText(
                        value,
                        'Communication address',
                        5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'City *',
                      controller: _city,
                      validator: (value) =>
                          Validators.requiredText(value, 'City', 2),
                    ),
                    const SizedBox(height: 12),
                    _SectionHeading('Operating states *'),
                    const SizedBox(height: 6),
                    Obx(() {
                      if (_coordinatorController
                          .isLoadingProfileOptions
                          .value) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (_coordinatorController
                          .profileOptionsErrorMessage
                          .value
                          .isNotEmpty) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _coordinatorController
                                  .profileOptionsErrorMessage
                                  .value,
                            ),
                            TextButton(
                              onPressed: _loadStateOptions,
                              child: const Text('Retry'),
                            ),
                          ],
                        );
                      }
                      final maxStates = _coordinatorController
                          .maxProfileOperatingStates
                          .value;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_selectedStates.length} of $maxStates selected',
                            style: TextStyle(color: AppColors.muted),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: _coordinatorController.profileStateOptions
                                .map((state) {
                                  return FilterChip(
                                    label: Text(state),
                                    selected: _selectedStates.contains(state),
                                    selectedColor:
                                        AppColors.profileIconBackground,
                                    onSelected: (value) {
                                      if (value &&
                                          _selectedStates.length >= maxStates) {
                                        return;
                                      }
                                      if (value) {
                                        _selectedStates.add(state);
                                      } else {
                                        _selectedStates.remove(state);
                                      }
                                    },
                                  );
                                })
                                .toList(),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: Obx(
                () => Center(
                  child: SizedBox(
                    width: 170,
                    height: 42,
                    child: AppButton(
                      label: 'Save changes',
                      loading: _coordinatorController.isSavingProfile.value,
                      onPressed: _save,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;

  const _SectionHeading(this.title);

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
  );
}

class _ReadOnlyField extends StatelessWidget {
  final String label;
  final String value;

  const _ReadOnlyField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: value,
    readOnly: true,
    decoration: InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.white,
    ),
  );
}
