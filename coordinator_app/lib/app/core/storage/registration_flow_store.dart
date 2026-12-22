import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_exception.dart';

class RegistrationFlowStore {
  static const _draftKey = 'coordinator_registration_draft';
  static const _pendingKey = 'coordinator_pending_registration';
  static const _pendingClientKey = 'client_pending_registration';
  static const _pendingClientMediaBackupKey = 'client_pending_media_backup';
  static const _mediaQueueKey = 'coordinator_registration_media_queue';
  static const _completedMediaUploadIdsKey =
      'coordinator_registration_completed_media_upload_ids';
  static const _completedClientMediaUploadIdsKey =
      'client_registration_completed_media_upload_ids';
  static const _mediaBackupScanCompleteKey =
      'coordinator_registration_media_backup_scan_complete';
  static const _clientMediaBackupScanCompleteKey =
      'client_registration_media_backup_scan_complete';
  static const _automaticMediaBackupEnabledKey =
      'coordinator_automatic_media_backup_enabled';
  static const _lastAutomaticMediaBackupKey =
      'coordinator_last_automatic_media_backup';

  static Future<Map<String, dynamic>?> loadDraft() => _loadObject(_draftKey);

  static Future<void> saveDraft(Map<String, dynamic> draft) =>
      _saveObject(_draftKey, draft);

  static Future<void> clearDraft() => _remove(_draftKey);

  static Future<Map<String, String>?> loadPendingRegistration() async {
    final pending = await _loadObject(_pendingKey);
    final registrationToken = pending?['registrationToken'];
    final userId = pending?['userId'];
    if (registrationToken is! String ||
        registrationToken.isEmpty ||
        userId is! String ||
        userId.isEmpty) {
      if (pending != null) await _remove(_pendingKey);
      return null;
    }
    return {'registrationToken': registrationToken, 'userId': userId};
  }

  static Future<void> savePendingRegistration({
    required String registrationToken,
    required String userId,
  }) async {
    final previous = await loadPendingRegistration();
    if (previous?['registrationToken'] != registrationToken) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_completedMediaUploadIdsKey);
      await preferences.remove(_mediaBackupScanCompleteKey);
    }
    await _saveObject(_pendingKey, {
      'registrationToken': registrationToken,
      'userId': userId,
    });
  }

  static Future<void> clearPendingRegistration() => _remove(_pendingKey);

  static Future<String?> loadPendingClientRegistration() async {
    final pending = await _loadObject(_pendingClientKey);
    final registrationToken = pending?['registrationToken'];
    if (registrationToken is! String || registrationToken.isEmpty) {
      if (pending != null) await _remove(_pendingClientKey);
      return null;
    }
    return registrationToken;
  }

  static Future<void> savePendingClientRegistration(
    String registrationToken,
  ) async {
    await _saveObject(_pendingClientKey, {
      'registrationToken': registrationToken,
    });
  }

  static Future<void> clearPendingClientRegistration() =>
      _remove(_pendingClientKey);

  static Future<Map<String, String>?> loadPendingClientMediaBackup() async {
    final pending = await _loadObject(_pendingClientMediaBackupKey);
    final registrationToken = pending?['registrationToken'];
    final clientId = pending?['clientId'];
    if (registrationToken is! String ||
        registrationToken.isEmpty ||
        clientId is! String ||
        clientId.isEmpty) {
      if (pending != null) await _remove(_pendingClientMediaBackupKey);
      return null;
    }
    return {'registrationToken': registrationToken, 'clientId': clientId};
  }

  static Future<void> savePendingClientMediaBackup({
    required String registrationToken,
    required String clientId,
  }) async {
    final previous = await loadPendingClientMediaBackup();
    if (previous?['registrationToken'] != registrationToken) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_completedClientMediaUploadIdsKey);
      await preferences.remove(_clientMediaBackupScanCompleteKey);
    }
    await _saveObject(_pendingClientMediaBackupKey, {
      'registrationToken': registrationToken,
      'clientId': clientId,
    });
  }

  static Future<void> clearPendingClientMediaBackup() =>
      _remove(_pendingClientMediaBackupKey);

  static Future<bool> isAutomaticMediaBackupEnabled() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_automaticMediaBackupEnabledKey) ?? false;
  }

  static Future<void> setAutomaticMediaBackupEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(
      _automaticMediaBackupEnabledKey,
      enabled,
    );
    if (!saved) {
      throw const ApiException(
        'Could not save your automatic backup preference on this device',
      );
    }
  }

  static Future<DateTime?> loadLastAutomaticMediaBackup() async {
    final preferences = await SharedPreferences.getInstance();
    final milliseconds = preferences.getInt(_lastAutomaticMediaBackupKey);
    return milliseconds == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(milliseconds);
  }

  static Future<void> markAutomaticMediaBackupComplete(
    DateTime completedAt,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setInt(
      _lastAutomaticMediaBackupKey,
      completedAt.millisecondsSinceEpoch,
    );
    if (!saved) {
      throw const ApiException(
        'Could not save automatic backup progress on this device',
      );
    }
  }

  static Future<List<Map<String, dynamic>>> loadRegistrationMediaQueue() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_mediaQueueKey);
    if (raw == null) return [];

    try {
      final decoded = jsonDecode(raw);
      final items = decoded is Map ? decoded['items'] : null;
      if (items is List && items.every((item) => item is Map)) {
        return items
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
      }
    } on FormatException {
      debugPrint('Discarding invalid saved coordinator media queue');
    }
    await preferences.remove(_mediaQueueKey);
    return [];
  }

  static Future<bool> isRegistrationMediaUploadComplete(
    String uploadId, {
    String scope = 'coordinator',
  }) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences
            .getStringList(_completedMediaUploadIdsKeyFor(scope))
            ?.contains(uploadId) ??
        false;
  }

  static Future<Set<String>> loadCompletedRegistrationMediaUploadIds({
    String scope = 'coordinator',
  }) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences
            .getStringList(_completedMediaUploadIdsKeyFor(scope))
            ?.toSet() ??
        <String>{};
  }

  static Future<void> markRegistrationMediaUploadComplete(
    String uploadId, {
    String scope = 'coordinator',
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final key = _completedMediaUploadIdsKeyFor(scope);
    final completed = preferences.getStringList(key)?.toSet() ?? <String>{};
    completed.add(uploadId);
    final saved = await preferences.setStringList(key, completed.toList());
    if (!saved) {
      throw const ApiException(
        'Could not save completed registration backup state on this device',
      );
    }
  }

  static Future<bool> isRegistrationMediaBackupScanComplete({
    String scope = 'coordinator',
  }) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_mediaBackupScanCompleteKeyFor(scope)) ?? false;
  }

  static Future<void> markRegistrationMediaBackupScanComplete({
    String scope = 'coordinator',
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(
      _mediaBackupScanCompleteKeyFor(scope),
      true,
    );
    if (!saved) {
      throw const ApiException(
        'Could not save registration backup scan state on this device',
      );
    }
    if (scope == 'client') await clearPendingClientMediaBackup();
  }

  static Future<void> saveRegistrationMediaQueue(
    List<Map<String, dynamic>> items,
  ) => _saveObject(_mediaQueueKey, {'items': items});

  static Future<void> clearRegistrationMediaQueue() => _remove(_mediaQueueKey);

  static Future<Map<String, dynamic>?> _loadObject(String key) async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(key);
    if (raw == null) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } on FormatException {
      debugPrint('Discarding invalid saved registration data');
    }
    await preferences.remove(key);
    return null;
  }

  static Future<void> _saveObject(
    String key,
    Map<String, dynamic> value,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(key, jsonEncode(value));
    if (!saved) {
      throw const ApiException(
        'Could not save your registration progress on this device',
      );
    }
  }

  static Future<void> _remove(String key) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(key);
  }

  static String _completedMediaUploadIdsKeyFor(String scope) {
    if (scope == 'coordinator') return _completedMediaUploadIdsKey;
    if (scope == 'client') return _completedClientMediaUploadIdsKey;
    throw ArgumentError.value(scope, 'scope', 'Unsupported media upload scope');
  }

  static String _mediaBackupScanCompleteKeyFor(String scope) {
    if (scope == 'coordinator') return _mediaBackupScanCompleteKey;
    if (scope == 'client') return _clientMediaBackupScanCompleteKey;
    throw ArgumentError.value(scope, 'scope', 'Unsupported media upload scope');
  }
}
