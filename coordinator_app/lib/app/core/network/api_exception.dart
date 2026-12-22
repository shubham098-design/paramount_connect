import 'dart:convert';

class ApiException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;

  const ApiException(this.message, {this.code, this.statusCode});

  factory ApiException.fromResponseData(
    Object? responseData, {
    int? statusCode,
  }) {
    final decoded = _decodeResponseData(responseData);
    if (decoded is! Map) {
      return ApiException(_statusFallback(statusCode), statusCode: statusCode);
    }

    final rawCode = decoded['code'];
    final code = rawCode is String ? rawCode : null;
    final rawMessage = decoded['message'];
    final message = rawMessage is String ? rawMessage.trim() : '';
    return ApiException(
      _friendlyMessage(
        code: code,
        message: message,
        statusCode: statusCode,
        errors: decoded['errors'],
      ),
      code: code,
      statusCode: statusCode,
    );
  }

  static const _genericServerError =
      'Something went wrong on our end. Please try again later.';

  static const _codeMessages = {
    'ACCOUNT_DELETED':
        'This account no longer exists. Contact your administrator.',
    'ACCOUNT_INACTIVE':
        'This account is currently inactive. Contact your administrator.',
    'ACCOUNT_LOCKED':
        'This account is temporarily locked. Please try again later.',
    'ACCOUNT_NOT_FOUND':
        'No account found for these sign-in details. Please check and try again.',
    'CORS_ORIGIN_DENIED': 'This app cannot connect to the requested service.',
    'DATABASE_UNAVAILABLE':
        'The service is temporarily unavailable. Please try again shortly.',
    'DUPLICATE_REQUEST':
        'A request is already pending or approved for this information.',
    'DUPLICATE_RESOURCE':
        'These details are already registered. Check them or sign in.',
    'DUPLICATE_PHONE': 'This phone number is already registered.',
    'DUPLICATE_EMAIL': 'This email address is already registered.',
    'DUPLICATE_PHONE_EMAIL':
        'This phone number and email address are already registered.',
    'FILE_NOT_FOUND': 'This document is not available yet.',
    'FILE_REQUIRED': 'Please choose a file and try again.',
    'FILE_TOO_LARGE': 'The file is larger than allowed. Choose a smaller file.',
    'FORBIDDEN': 'You do not have permission to do that.',
    'INTERNAL_ERROR': _genericServerError,
    'INVALID_CREDENTIALS':
        'Those sign-in details do not match. Check them and try again.',
    'INVALID_DOCUMENT_TYPE':
        'That document type is not accepted. Choose a requested document.',
    'INVALID_FILE_TYPE': 'This file type is not supported.',
    'INVALID_ID': 'This item could not be found. Refresh and try again.',
    'INVALID_OTP': 'The verification code is incorrect or expired.',
    'INVALID_OTP_TOKEN': 'Your verification session expired. Please try again.',
    'INVALID_REFERRAL': 'The referral code is invalid or has expired.',
    'INVALID_REGISTRATION_TOKEN':
        'Your registration session expired. Please start again.',
    'INVALID_PASSWORD': 'Password is wrong. Please try again.',
    'INVALID_REFRESH_TOKEN': 'Your session expired. Please sign in again.',
    'INVALID_SIGNATURE': 'The request could not be verified.',
    'INVALID_SHARE_ITEMS': 'One or more selected items cannot be shared.',
    'INVALID_STATUS': 'This item has changed. Refresh and try again.',
    'INVALID_TOKEN': 'Your session expired. Please sign in again.',
    'NOT_FOUND': 'We could not find that information. Refresh and try again.',
    'OUT_OF_SCOPE': 'Choose a location approved for your account.',
    'PASSWORD_CHANGE_REQUIRED': 'Change your temporary password to continue.',
    'OTP_COOLDOWN': 'Please wait before requesting another verification code.',
    'PAYLOAD_TOO_LARGE':
        'The submitted information is too large. Reduce it and try again.',
    'PROVIDER_UNAVAILABLE':
        'Messaging is temporarily unavailable. Please try again later.',
    'RATE_LIMITED': 'Too many attempts. Please wait a moment and try again.',
    'REFERRAL_VERIFICATION_REQUIRED':
        'Verify a valid referral code before activating your account.',
    'STORAGE_NOT_CONFIGURED':
        'Document uploads are temporarily unavailable. Please contact support.',
    'STORAGE_PROVIDER_ERROR':
        'We could not process this document. Please try again later.',
    'INVALID_UPLOAD': 'The file could not be uploaded. Check it and try again.',
    'UNAUTHORIZED': 'Your session expired. Please sign in again.',
    'WEBHOOK_UNAVAILABLE':
        'This service is temporarily unavailable. Please try again later.',
  };

  static Object? _decodeResponseData(Object? data) {
    if (data is String) {
      try {
        return jsonDecode(data);
      } on FormatException {
        return null;
      }
    }
    if (data is List<int>) {
      try {
        return jsonDecode(utf8.decode(data));
      } on FormatException {
        return null;
      }
    }
    return data;
  }

  static String _friendlyMessage({
    required String? code,
    required String message,
    required int? statusCode,
    required Object? errors,
  }) {
    if (errors is List) {
      return _validationMessage(errors);
    }
    if (code == 'VALIDATION_ERROR') {
      return message.isNotEmpty && !_looksTechnical(message)
          ? message
          : 'Please check the information you entered and try again.';
    }

    final codeMessage = code == null ? null : _codeMessages[code];
    if (codeMessage != null) return codeMessage;
    if (statusCode != null && statusCode >= 500) {
      return _genericServerError;
    }
    if (message.isNotEmpty && !_looksTechnical(message)) return message;
    return _statusFallback(statusCode);
  }

  static String _validationMessage(Object? rawErrors) {
    if (rawErrors is! List || rawErrors.isEmpty) {
      return 'Please check the information you entered and try again.';
    }
    final details = rawErrors
        .whereType<Map>()
        .take(3)
        .map((error) => _validationDetail(error['field'], error['message']))
        .where((detail) => detail.isNotEmpty)
        .toList();
    return details.isEmpty
        ? 'Please check the information you entered and try again.'
        : details.join(' ');
  }

  static String _validationDetail(Object? rawField, Object? rawIssue) {
    final field = rawField is String ? rawField : '';
    final label = _fieldLabel(field);
    final issue = rawIssue is String ? rawIssue.trim() : '';
    final lowerIssue = issue.toLowerCase();
    if (issue.isEmpty) return '$label is invalid.';
    if (lowerIssue.contains('required') ||
        lowerIssue.contains('received undefined') ||
        lowerIssue.contains('received null')) {
      return '$label is required.';
    }
    if (field == 'email' || lowerIssue.contains('email')) {
      return 'Enter a valid email address.';
    }
    if (field == 'mobile' || field == 'phone') {
      return 'Enter a valid mobile number.';
    }
    if (lowerIssue.contains('too small')) {
      final minimum = RegExp(r'>=\s*(\d+)').firstMatch(issue)?.group(1);
      if (minimum == '1') return '$label is required.';
      return '$label is too short.';
    }
    if (lowerIssue.contains('too big')) return '$label is too long.';
    if (_looksTechnical(issue)) return 'Check $label and try again.';
    return issue;
  }

  static String _fieldLabel(String field) {
    const labels = {
      'city': 'City',
      'email': 'Email',
      'identifier': 'Email or mobile number',
      'name': 'Name',
      'mobile': 'Mobile number',
      'password': 'Password',
      'proposalLocation': 'Proposal location',
      'proposalCity': 'Proposal city',
      'proposalType': 'Proposal type',
    };
    final segments = field.split('.').where((part) => part.isNotEmpty);
    final key = segments.isEmpty ? '' : segments.last;
    if (labels.containsKey(key)) return labels[key]!;
    if (key.isEmpty) return 'This field';
    return key
        .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'),
          (match) => '${match[1]} ${match[2]}',
        )
        .replaceAll('_', ' ')
        .replaceFirstMapped(
          RegExp(r'^[a-z]'),
          (match) => match[0]!.toUpperCase(),
        );
  }

  static bool _looksTechnical(String message) {
    final lower = message.toLowerCase();
    return lower.contains('mongoose') ||
        lower.contains('mongodb') ||
        lower.contains('expected string') ||
        lower.contains('expected number') ||
        lower.contains('invalid input') ||
        lower.contains('stack trace') ||
        lower.contains('\n    at ');
  }

  static String _statusFallback(int? statusCode) {
    if (statusCode == 401) return 'Your session expired. Please sign in again.';
    if (statusCode == 403) return 'You do not have permission to do that.';
    if (statusCode == 404) {
      return 'We could not find that information. Refresh and try again.';
    }
    if (statusCode == 413) {
      return 'The submitted information is too large. Reduce it and try again.';
    }
    if (statusCode == 429) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (statusCode != null && statusCode >= 500) return _genericServerError;
    return 'Please check the information and try again.';
  }

  @override
  String toString() => message;
}
