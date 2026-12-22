class ClientModel {
  final String? id;
  final String name;
  final String city;
  final String proposalCity;
  final String proposalLocation;
  final String proposalType;
  final String status;
  final String? agreementStatus;
  final String? callStatus;
  final DateTime? callDueAt;
  final List<String> gender;
  final String? mobile;
  final String? email;
  final bool contactPrivacy;

  ClientModel({
    this.id,
    required this.name,
    required this.city,
    required this.proposalCity,
    required this.proposalLocation,
    required this.status,
    this.proposalType = '',
    this.agreementStatus = 'Pending',
    this.callStatus = 'Pending',
    this.callDueAt,
    this.gender = const [],
    this.mobile,
    this.email,
    this.contactPrivacy = true,
  });

  factory ClientModel.fromJson(Map<String, dynamic> json) {
    final rawGender = json['gender'];
    final gender = rawGender is List
        ? rawGender.whereType<String>().toList()
        : <String>[];
    final proposalStatus = json['proposalStatus'] ?? json['status'];

    return ClientModel(
      id: (json['_id'] ?? json['id'])?.toString(),
      name: json['name'] is String ? json['name'] as String : '',
      city: json['city'] is String ? json['city'] as String : '',
      proposalCity: json['proposalCity'] is String
          ? json['proposalCity'] as String
          : '',
      proposalLocation: json['proposalLocation'] is String
          ? json['proposalLocation'] as String
          : '',
      proposalType: json['proposalType'] is String
          ? json['proposalType'] as String
          : '',
      status: _displayStatus(proposalStatus),
      agreementStatus: _displayStatus(
        json['agreementStatus'],
        fallback: 'Pending',
      ),
      callStatus: _displayStatus(json['callStatus'], fallback: 'Pending'),
      callDueAt: json['callDueAt'] is String
          ? DateTime.tryParse(json['callDueAt'] as String)
          : null,
      gender: gender,
      mobile: json['mobile'] is String ? json['mobile'] as String : null,
      email: json['email'] is String ? json['email'] as String : null,
      contactPrivacy: json['contactPrivacy'] is bool
          ? json['contactPrivacy'] as bool
          : true,
    );
  }

  Map<String, dynamic> toApiJson() => {
    'name': name,
    'city': city,
    'proposalCity': proposalCity,
    'proposalLocation': proposalLocation,
    'proposalType': proposalType,
    'gender': gender.map((value) => value.toLowerCase()).toList(),
    'contactPrivacy': contactPrivacy,
    if (mobile != null && mobile!.isNotEmpty) 'mobile': mobile,
    if (email != null && email!.isNotEmpty) 'email': email,
  };

  static String _displayStatus(
    Object? status, {
    String fallback = 'Under review',
  }) {
    if (status is! String || status.isEmpty) return fallback;
    return status
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }
}
