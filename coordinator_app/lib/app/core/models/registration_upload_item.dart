class RegistrationUploadItem {
  final String uploadId;
  final String originalName;
  final String mimeType;
  final int size;
  final String? registrationToken;
  final String uploadScope;
  final int attempt;

  const RegistrationUploadItem({
    required this.uploadId,
    required this.originalName,
    required this.mimeType,
    required this.size,
    this.registrationToken,
    this.uploadScope = 'coordinator',
    this.attempt = 0,
  });

  String get extension => switch (mimeType) {
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'application/pdf' => 'pdf',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document' =>
      'docx',
    _ => throw StateError('Unsupported registration upload type: $mimeType'),
  };

  String get stagedFileName => '$uploadId.$extension';
  String get taskId => 'registration-media-$uploadId-$attempt';

  RegistrationUploadItem copyWith({
    String? registrationToken,
    String? uploadScope,
    int? attempt,
  }) {
    return RegistrationUploadItem(
      uploadId: uploadId,
      originalName: originalName,
      mimeType: mimeType,
      size: size,
      registrationToken: registrationToken ?? this.registrationToken,
      uploadScope: uploadScope ?? this.uploadScope,
      attempt: attempt ?? this.attempt,
    );
  }

  Map<String, dynamic> toJson() => {
    'uploadId': uploadId,
    'originalName': originalName,
    'mimeType': mimeType,
    'size': size,
    if (registrationToken != null) 'registrationToken': registrationToken,
    if (uploadScope != 'coordinator') 'uploadScope': uploadScope,
    'attempt': attempt,
  };

  factory RegistrationUploadItem.fromJson(Map<String, dynamic> json) {
    final uploadId = json['uploadId'];
    final originalName = json['originalName'];
    final mimeType = json['mimeType'];
    final size = json['size'];
    final registrationToken = json['registrationToken'];
    final uploadScope = json['uploadScope'] ?? 'coordinator';
    final attempt = json['attempt'] ?? 0;
    if (uploadId is! String ||
        !RegExp(r'^[a-f\d]{32}$', caseSensitive: false).hasMatch(uploadId) ||
        originalName is! String ||
        originalName.isEmpty ||
        mimeType is! String ||
        size is! int ||
        size <= 0 ||
        (registrationToken != null && registrationToken is! String) ||
        (uploadScope != 'coordinator' && uploadScope != 'client') ||
        attempt is! int ||
        attempt < 0) {
      throw const FormatException('Saved coordinator upload data is invalid');
    }

    final item = RegistrationUploadItem(
      uploadId: uploadId,
      originalName: originalName,
      mimeType: mimeType,
      size: size,
      registrationToken: registrationToken as String?,
      uploadScope: uploadScope as String,
      attempt: attempt,
    );
    item.extension;
    return item;
  }
}
