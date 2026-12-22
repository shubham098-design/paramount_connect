class CoordinatorModel {
  final String name;
  final String id;
  final String email;
  final String mobile;
  final String homeBase;
  final String bloodGroup;
  final String status;
  final String referralCode;
  final List<String> approvedStates;
  final String city;
  final String fatherName;
  final String dateOfBirth;
  final String gender;
  final String maritalStatus;
  final String emergencyContactNumber;
  final String permanentAddress;
  final String communicationAddress;
  final bool hasProfilePhoto;

  CoordinatorModel({
    required this.name,
    required this.id,
    required this.email,
    required this.mobile,
    required this.homeBase,
    required this.bloodGroup,
    required this.status,
    required this.referralCode,
    required this.approvedStates,
    required this.city,
    required this.fatherName,
    required this.dateOfBirth,
    required this.gender,
    required this.maritalStatus,
    required this.emergencyContactNumber,
    required this.permanentAddress,
    required this.communicationAddress,
    this.hasProfilePhoto = false,
  });

  factory CoordinatorModel.fromJson(Map<String, dynamic> json) {
    String value(Object? raw, {String fallback = '-'}) =>
        raw is String && raw.trim().isNotEmpty ? raw.trim() : fallback;

    final states = json['operatingStates'];
    return CoordinatorModel(
      name: value(json['name']),
      id: value(json['coordinatorCode']),
      email: value(json['email']),
      mobile: value(json['mobile']),
      homeBase: value(json['homeBase']),
      bloodGroup: value(json['bloodGroup'], fallback: 'Not provided'),
      status: _displayStatus(value(json['status'])),
      referralCode: value(json['referralCodeUsed']),
      approvedStates: states is List
          ? states
                .whereType<String>()
                .where((state) => state.isNotEmpty)
                .toList()
          : const [],
      city: value(json['city'] ?? json['homeBase']),
      fatherName: value(json['fatherName']),
      dateOfBirth: _dateValue(json['dateOfBirth']),
      gender: value(json['gender']),
      maritalStatus: value(json['maritalStatus'], fallback: 'Not provided'),
      emergencyContactNumber: value(json['emergencyContactNumber']),
      permanentAddress: value(json['permanentAddress']),
      communicationAddress: value(json['communicationAddress']),
      hasProfilePhoto: json['hasProfilePhoto'] == true,
    );
  }
}

String _dateValue(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) return '-';
  final date = DateTime.tryParse(raw);
  if (date == null) return raw;
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

String _displayStatus(String status) => status.isEmpty
    ? status
    : '${status[0].toUpperCase()}${status.substring(1).toLowerCase()}';
