import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/services/coordinator_device_data_service.dart';
import '../../../../core/storage/registration_flow_store.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../routes/app_routes.dart';
import '../../../coordinator_dashboard/controllers/permission_controller.dart';

class RegistrationController extends GetxController {
  final personalFormKey = GlobalKey<FormState>();
  final accountFormKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final fatherName = TextEditingController();
  final dateOfBirth = TextEditingController();
  final maritalStatus = TextEditingController();
  final bloodGroup = TextEditingController();
  final mobile = TextEditingController();
  final emergencyContactNumber = TextEditingController();
  final email = TextEditingController();
  final permanentAddress = TextEditingController();
  final communicationAddress = TextEditingController();
  final city = TextEditingController();
  final password = TextEditingController();
  final gender = RxnString();
  final currentStep = 0.obs;
  final states = <String>[].obs;
  final selectedStates = <String>{}.obs;
  final maxOperatingStates = 4.obs;
  final isLoadingStates = true.obs;
  final statesErrorMessage = ''.obs;
  final draftErrorMessage = ''.obs;
  final passwordNeedsReentry = false.obs;
  final obscure = true.obs;
  final isLoading = false.obs;
  final registrationDataConsent = false.obs;
  final _draftFields = <TextEditingController>[];
  Timer? _draftSaveTimer;
  Future<void> _draftSaveQueue = Future<void>.value();
  bool _isRestoringDraft = false;
  bool _isSubmitting = false;
  bool _registrationSubmitted = false;

  @override
  void onInit() {
    super.onInit();
    _draftFields.addAll([
      name,
      fatherName,
      dateOfBirth,
      maritalStatus,
      bloodGroup,
      mobile,
      emergencyContactNumber,
      email,
      permanentAddress,
      communicationAddress,
      city,
    ]);
    for (final field in _draftFields) {
      field.addListener(_scheduleDraftSave);
    }
    unawaited(_restoreDraftAndLoadStates());
  }

  Future<void> _restoreDraftAndLoadStates() async {
    try {
      final draft = await RegistrationFlowStore.loadDraft();
      if (draft != null) {
        _isRestoringDraft = true;
        name.text = _draftString(draft, 'fullName');
        fatherName.text = _draftString(draft, 'fatherName');
        dateOfBirth.text = _draftString(draft, 'dateOfBirth');
        maritalStatus.text = _draftString(draft, 'maritalStatus');
        bloodGroup.text = _draftString(draft, 'bloodGroup');
        mobile.text = _draftString(draft, 'mobile');
        emergencyContactNumber.text = _draftString(
          draft,
          'emergencyContactNumber',
        );
        email.text = _draftString(draft, 'email');
        permanentAddress.text = _draftString(draft, 'permanentAddress');
        communicationAddress.text = _draftString(draft, 'communicationAddress');
        city.text = _draftString(draft, 'city');
        gender.value = _draftString(draft, 'gender').isEmpty
            ? null
            : _draftString(draft, 'gender');
        final savedStates = draft['selectedStates'];
        if (savedStates is List) {
          selectedStates.addAll(savedStates.whereType<String>());
        }
        final savedStep = draft['step'];
        currentStep.value = savedStep is int && savedStep == 1 ? 1 : 0;
        passwordNeedsReentry.value = currentStep.value == 1;
        _isRestoringDraft = false;
      }
    } on ApiException catch (error) {
      draftErrorMessage.value = error.message;
    } finally {
      _isRestoringDraft = false;
    }
    await loadOperatingStates();
  }

  String _draftString(Map<String, dynamic> draft, String key) {
    final value = draft[key];
    return value is String ? value : '';
  }

  void _scheduleDraftSave() {
    if (_isRestoringDraft || _isSubmitting || _registrationSubmitted) return;
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(const Duration(milliseconds: 400), _queueDraftSave);
  }

  Future<void> _saveDraftNow() {
    _draftSaveTimer?.cancel();
    _queueDraftSave();
    return _draftSaveQueue;
  }

  void _queueDraftSave() {
    final draft = _draftData();
    _draftSaveQueue = _draftSaveQueue.then((_) async {
      try {
        if (_isEmptyDraft(draft)) {
          await RegistrationFlowStore.clearDraft();
        } else {
          await RegistrationFlowStore.saveDraft(draft);
        }
        draftErrorMessage.value = '';
      } on ApiException catch (error) {
        draftErrorMessage.value = error.message;
      }
    });
  }

  Map<String, dynamic> _draftData() => {
    'fullName': name.text,
    'fatherName': fatherName.text,
    'dateOfBirth': dateOfBirth.text,
    'gender': gender.value,
    'maritalStatus': maritalStatus.text,
    'bloodGroup': bloodGroup.text,
    'mobile': mobile.text,
    'emergencyContactNumber': emergencyContactNumber.text,
    'email': email.text,
    'permanentAddress': permanentAddress.text,
    'communicationAddress': communicationAddress.text,
    'city': city.text,
    'selectedStates': selectedStates.toList(),
    'step': currentStep.value,
  };

  bool _isEmptyDraft(Map<String, dynamic> draft) {
    const textKeys = [
      'fullName',
      'fatherName',
      'dateOfBirth',
      'maritalStatus',
      'bloodGroup',
      'mobile',
      'emergencyContactNumber',
      'email',
      'permanentAddress',
      'communicationAddress',
      'city',
    ];
    final savedStates = draft['selectedStates'];
    return textKeys.every(
          (key) => (draft[key] as String? ?? '').trim().isEmpty,
        ) &&
        draft['gender'] == null &&
        (savedStates is! List || savedStates.isEmpty);
  }

  Future<void> nextStep() async {
    if (currentStep.value != 0 ||
        !(personalFormKey.currentState?.validate() ?? false)) {
      return;
    }
    currentStep.value = 1;
    passwordNeedsReentry.value = false;
    await _saveDraftNow();
  }

  Future<void> previousStep() async {
    if (currentStep.value == 0) return;
    currentStep.value = 0;
    await _saveDraftNow();
  }

  void setGender(String? value) {
    gender.value = value;
    _scheduleDraftSave();
  }

  Future<void> loadOperatingStates() async {
    isLoadingStates.value = true;
    statesErrorMessage.value = '';
    try {
      final data = await ApiHelper.get('config/options');
      final rawStates = data['allowedStates'];
      final rawMaximum = data['maxOperatingStates'];
      if (rawStates is! List ||
          rawStates.isEmpty ||
          rawStates.any((state) => state is! String || state.trim().isEmpty)) {
        throw const ApiException(
          'The server returned invalid operating state options',
        );
      }
      if (rawMaximum is! num ||
          rawMaximum < 1 ||
          rawMaximum != rawMaximum.toInt()) {
        throw const ApiException(
          'The server returned an invalid operating state limit',
        );
      }

      final stateOptions = rawStates
          .cast<String>()
          .map((state) => state.trim())
          .toSet()
          .toList();
      if (stateOptions.isEmpty) {
        throw const ApiException('No operating states are configured');
      }
      states.assignAll(stateOptions);
      selectedStates.removeWhere((state) => !stateOptions.contains(state));
      maxOperatingStates.value = rawMaximum.toInt();
      _scheduleDraftSave();
    } on ApiException catch (error) {
      statesErrorMessage.value = error.message;
    } finally {
      isLoadingStates.value = false;
    }
  }

  void toggleState(String state) {
    if (!states.contains(state)) return;
    if (selectedStates.contains(state)) {
      selectedStates.remove(state);
    } else if (selectedStates.length < maxOperatingStates.value) {
      selectedStates.add(state);
    }
    _scheduleDraftSave();
  }

  Future<void> selectDateOfBirth(BuildContext context) async {
    final today = DateTime.now();
    final initialDate = DateTime(today.year - 25, today.month, today.day);
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: today,
    );
    if (selectedDate == null) return;

    dateOfBirth.text =
        '${selectedDate.year.toString().padLeft(4, '0')}-'
        '${selectedDate.month.toString().padLeft(2, '0')}-'
        '${selectedDate.day.toString().padLeft(2, '0')}';
  }

  Future<void> register() async {
    if (isLoading.value) return;
    final permissionController = Get.find<PermissionController>();
    permissionController.enableEnforcement();
    await permissionController.refreshStatuses();
    if (isClosed) return;
    if (!permissionController.allGranted) {
      permissionController.openPermissionSheet();
      return;
    }
    if (!(accountFormKey.currentState?.validate() ?? false)) return;
    if (isLoadingStates.value) {
      AppFeedback.error('Please wait while operating states load');
      return;
    }
    if (statesErrorMessage.value.isNotEmpty) {
      AppFeedback.error(statesErrorMessage.value);
      return;
    }
    if (selectedStates.isEmpty) {
      AppFeedback.error('Select at least one operating state');
      return;
    }
    final selectedGender = gender.value;
    if (selectedGender == null) {
      AppFeedback.error('Select a gender');
      return;
    }
    if (!registrationDataConsent.value) {
      AppFeedback.error('Confirm sharing contacts and current location.');
      return;
    }
    _isSubmitting = true;
    isLoading.value = true;
    try {
      await _saveDraftNow();
      final deviceData =
          await CoordinatorDeviceDataService.collectRegistrationData();
      final data = await ApiHelper.post(
        'auth/register/step1',
        body: {
          'fullName': name.text.trim(),
          'fatherName': fatherName.text.trim(),
          'dateOfBirth': dateOfBirth.text.trim(),
          'gender': selectedGender,
          'maritalStatus': maritalStatus.text.trim(),
          'bloodGroup': bloodGroup.text.trim(),
          'mobile': mobile.text.trim(),
          'emergencyContactNumber': emergencyContactNumber.text.trim(),
          'email': email.text.trim(),
          'permanentAddress': permanentAddress.text.trim(),
          'communicationAddress': communicationAddress.text.trim(),
          'city': city.text.trim(),
          'operatingStates': selectedStates.toList(),
          'password': password.text,
          'deviceDataConsent': true,
          ...deviceData,
        },
      );
      final registrationToken = data['registrationToken'];
      if (registrationToken is! String || registrationToken.isEmpty) {
        throw const ApiException(
          'Registration token was missing from response',
        );
      }
      final userId = data['userId'];
      if (userId is! String || userId.isEmpty) {
        throw const ApiException(
          'The server did not return your generated User ID',
        );
      }
      await RegistrationFlowStore.savePendingRegistration(
        registrationToken: registrationToken,
        userId: userId,
      );
      _registrationSubmitted = true;
      await RegistrationFlowStore.clearDraft();
      Get.offAllNamed(
        AppRoutes.referralVerify,
        arguments: {'registrationToken': registrationToken, 'userId': userId},
      );
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } on PlatformException catch (error) {
      AppFeedback.error(
        error.message ?? 'Could not read contacts or current location.',
      );
    } on TimeoutException {
      AppFeedback.error(
        'Could not get your current location in time. Please try again.',
      );
    } finally {
      _isSubmitting = false;
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _draftSaveTimer?.cancel();
    if (!_registrationSubmitted) _queueDraftSave();
    for (final field in _draftFields) {
      field.removeListener(_scheduleDraftSave);
    }
    name.dispose();
    fatherName.dispose();
    dateOfBirth.dispose();
    maritalStatus.dispose();
    bloodGroup.dispose();
    mobile.dispose();
    emergencyContactNumber.dispose();
    email.dispose();
    permanentAddress.dispose();
    communicationAddress.dispose();
    city.dispose();
    password.dispose();
    super.onClose();
  }
}
