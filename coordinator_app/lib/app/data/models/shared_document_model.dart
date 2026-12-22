class SharedDocumentModel {
  final String key;
  final String label;
  final String status;
  final bool fileAvailable;
  final String? fileName;
  final String? mimeType;

  const SharedDocumentModel({
    required this.key,
    required this.label,
    required this.status,
    required this.fileAvailable,
    this.fileName,
    this.mimeType,
  });

  factory SharedDocumentModel.fromJson(Map<String, dynamic> json) {
    if (json['key'] is! String || json['label'] is! String) {
      throw const FormatException('Shared document is invalid');
    }
    return SharedDocumentModel(
      key: json['key'] as String,
      label: json['label'] as String,
      status: json['status'] is String ? json['status'] as String : 'pending',
      fileAvailable: json['fileAvailable'] == true,
      fileName: json['fileName'] is String ? json['fileName'] as String : null,
      mimeType: json['mimeType'] is String ? json['mimeType'] as String : null,
    );
  }

  bool get isApproved => status == 'available';
}
