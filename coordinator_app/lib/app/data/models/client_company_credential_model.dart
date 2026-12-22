class ClientCompanyCredentialModel {
  final String key;
  final String label;
  final String status;
  final bool hasFile;

  const ClientCompanyCredentialModel({
    required this.key,
    required this.label,
    required this.status,
    required this.hasFile,
  });

  factory ClientCompanyCredentialModel.fromJson(Map<String, dynamic> json) {
    if (json['key'] is! String || json['label'] is! String) {
      throw const FormatException('Company information request is invalid');
    }
    final status = json['status'];
    if (status is! String ||
        !const {
          'not_requested',
          'pending',
          'approved',
          'rejected',
        }.contains(status)) {
      throw const FormatException(
        'Company information request has an invalid status',
      );
    }
    return ClientCompanyCredentialModel(
      key: json['key'] as String,
      label: json['label'] as String,
      status: status,
      hasFile: json['hasFile'] == true,
    );
  }

  bool get canRequest => status == 'not_requested' || status == 'rejected';
}
