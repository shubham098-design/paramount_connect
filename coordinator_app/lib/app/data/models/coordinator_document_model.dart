class CoordinatorDocumentModel {
  final String type;
  final String status;
  final String? fileName;
  final String? reviewNote;

  const CoordinatorDocumentModel({
    required this.type,
    required this.status,
    this.fileName,
    this.reviewNote,
  });

  String get label => switch (type) {
    'signed_agreement' => 'Signed Coordinator Agreement',
    'educational_certificate' => 'Educational Certificate',
    'gst_professional_certificate' => 'GST / Professional Certificate',
    _ =>
      type
          .split('_')
          .map(
            (word) => word.isEmpty
                ? word
                : '${word[0].toUpperCase()}${word.substring(1)}',
          )
          .join(' '),
  };

  String get displayStatus => switch (status) {
    'missing' => 'Missing',
    'uploaded' => 'Uploaded',
    'verified' => 'Verified',
    'rejected' => 'Rejected',
    _ => status,
  };

  bool get canUpload => status != 'verified';

  factory CoordinatorDocumentModel.fromJson(Map<String, dynamic> json) {
    final type = json['type'];
    final status = json['status'];
    if (type is! String ||
        status is! String ||
        !const {
          'signed_agreement',
          'educational_certificate',
          'gst_professional_certificate',
        }.contains(type) ||
        !const {
          'missing',
          'uploaded',
          'verified',
          'rejected',
        }.contains(status)) {
      throw const FormatException('Coordinator document data is invalid');
    }
    return CoordinatorDocumentModel(
      type: type,
      status: status,
      fileName: json['fileName'] is String ? json['fileName'] as String : null,
      reviewNote: json['reviewNote'] is String
          ? json['reviewNote'] as String
          : null,
    );
  }
}
