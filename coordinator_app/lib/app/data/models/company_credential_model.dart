class CompanyCredentialModel {
  final String key;
  final String label;
  final String value;
  final bool coordinatorCanRequest;
  final bool hasFile;
  final String requestStatus;
  final String? fileName;
  final String? mimeType;

  const CompanyCredentialModel({
    required this.key,
    required this.label,
    required this.value,
    required this.coordinatorCanRequest,
    required this.hasFile,
    this.requestStatus = 'not_requested',
    this.fileName,
    this.mimeType,
  });

  factory CompanyCredentialModel.fromJson(Map<String, dynamic> json) {
    if (json['key'] is! String || json['label'] is! String) {
      throw const FormatException('Company credential is invalid');
    }
    return CompanyCredentialModel(
      key: json['key'] as String,
      label: json['label'] as String,
      value: json['value'] is String ? json['value'] as String : '',
      coordinatorCanRequest: json['coordinatorCanRequest'] == true,
      hasFile: json['hasFile'] == true,
      requestStatus: json['requestStatus'] is String
          ? json['requestStatus'] as String
          : 'not_requested',
      fileName: json['fileName'] is String ? json['fileName'] as String : null,
      mimeType: json['mimeType'] is String ? json['mimeType'] as String : null,
    );
  }
}
