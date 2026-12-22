import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:background_downloader/background_downloader.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import '../config/app_features.dart';
import '../network/api_exception.dart';
import '../models/registration_upload_item.dart';
import '../network/api_helper.dart';
import '../storage/registration_flow_store.dart';
import 'coordinator_device_data_service.dart';

class CoordinatorMediaUploadService extends GetxService {
  static const _group = 'coordinatorRegistrationMedia';
  static const _directory = 'coordinator_registration_uploads';
  static const _maxFileSize = 5 * 1024 * 1024;
  static const _maxAttempts = 5;
  static const _scanBatchSize = 25;

  final pendingUploads = <RegistrationUploadItem>[].obs;
  final statuses = <String, String>{}.obs;
  final progress = <String, double>{}.obs;
  final errors = <String, String>{}.obs;
  final initializationError = ''.obs;

  final FileDownloader _downloader = FileDownloader();
  StreamSubscription<TaskUpdate>? _updates;
  bool _initialized = false;
  Future<void>? _backupFuture;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _downloader.configure(
        androidConfig: [(Config.runInForeground, Config.always)],
      );
      if (!AppFeatures.fileUploadsEnabled) {
        await _downloader.cancelAll(group: _group);
        final queuedItems = await _loadQueue();
        for (final item in queuedItems) {
          final file = await _stagedFile(item);
          if (await file.exists()) await file.delete();
        }
        await _saveQueue([]);
        _initialized = true;
        initializationError.value = '';
        return;
      }
      _downloader.configureNotificationForGroup(
        _group,
        running: const TaskNotification(
          'Account media backup in progress',
          'Queued files are uploading in the background.',
        ),
        complete: const TaskNotification(
          'Account media uploads finished',
          'Open the app to check the backup results.',
        ),
        error: const TaskNotification(
          'Account media backup needs attention',
          'Some upload tasks failed. Open the app to retry them.',
        ),
        progressBar: false,
        groupNotificationId: 'coordinatorMediaUploads',
      );
      _updates = _downloader.updates.listen(
        _handleUpdate,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint(
            'Coordinator media upload updates failed: $error\n$stackTrace',
          );
        },
      );
      await _downloader.start();
      _initialized = true;
      initializationError.value = '';
      await _schedulePersistedUploads();
    } on Exception catch (error, stackTrace) {
      initializationError.value = error.toString();
      debugPrint(
        'Could not initialize coordinator uploads: $error\n$stackTrace',
      );
    }
  }

  Future<RegistrationUploadItem> stageFile({
    required Stream<List<int>> contents,
    required String originalName,
    required String mimeType,
    String uploadScope = 'coordinator',
    String? uploadId,
  }) async {
    if (!AppFeatures.fileUploadsEnabled) {
      throw const ApiException('File uploads are temporarily disabled.');
    }
    _validateUploadScope(uploadScope);
    final id = uploadId ?? _newUploadId();
    if (!RegExp(r'^[a-f\d]{32}$', caseSensitive: false).hasMatch(id)) {
      throw const FormatException('The upload identity is invalid.');
    }
    final items = await _loadQueue();
    final queued = items.firstWhereOrNull(
      (item) => item.uploadId == id && item.uploadScope == uploadScope,
    );
    if (queued != null) return queued;
    final extension = _extensionForMime(mimeType);
    final safeName = _safeName(originalName);
    final directory = await _queueDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}$id.$extension',
    );
    final sink = file.openWrite();
    var size = 0;
    final signature = <int>[];
    try {
      await for (final chunk in contents) {
        size += chunk.length;
        if (size > _maxFileSize) {
          throw const FormatException(
            'Each selected file must be 5 MB or less.',
          );
        }
        if (signature.length < 8) {
          signature.addAll(chunk.take(8 - signature.length));
        }
        sink.add(chunk);
      }
      await sink.flush();
      await sink.close();
      if (size == 0) {
        throw const FormatException('The selected file is empty.');
      }
      if (!_hasValidSignature(signature, mimeType)) {
        throw const FormatException(
          'The file contents do not match the discovered file type.',
        );
      }
      final saved = RegistrationUploadItem(
        uploadId: id,
        originalName: safeName,
        mimeType: mimeType,
        size: size,
        uploadScope: uploadScope,
      );
      items.add(saved);
      await _saveQueue(items);
      return saved;
    } on Object {
      await sink.close();
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  Future<void> removeUnsubmitted(RegistrationUploadItem item) async {
    if (item.registrationToken != null) return;
    final items = await _loadQueue();
    items.removeWhere((queued) => queued.uploadId == item.uploadId);
    await _saveQueue(items);
    final file = await _stagedFile(item);
    if (await file.exists()) await file.delete();
    pendingUploads.assignAll(items);
  }

  Future<bool> hasStagedFile(RegistrationUploadItem item) async {
    return (await _stagedFile(item)).exists();
  }

  Future<int> enqueueRegistrationUploadBatch({
    String? registrationToken,
    String uploadScope = 'coordinator',
    required Iterable<RegistrationUploadItem> selected,
  }) async {
    if (!AppFeatures.fileUploadsEnabled) {
      await initialize();
      return 0;
    }
    _validateUploadScope(uploadScope);
    if (!_initialized) await initialize();
    if (!_initialized) {
      throw ApiException(
        initializationError.value.isEmpty
            ? 'Background uploads are unavailable on this device.'
            : initializationError.value,
      );
    }
    await _checkNotificationPermission();

    final selectedIds = selected.map((item) => item.uploadId).toSet();
    final items = await _loadQueue();
    final tokenized = items
        .map(
          (item) =>
              registrationToken != null &&
                  item.uploadScope == uploadScope &&
                  selectedIds.contains(item.uploadId)
              ? item.copyWith(registrationToken: registrationToken)
              : item,
        )
        .toList();
    await _saveQueue(tokenized);
    var enqueuedCount = 0;
    for (final item in tokenized) {
      if (!selectedIds.contains(item.uploadId)) continue;
      if (await _enqueue(item)) enqueuedCount++;
    }
    return enqueuedCount;
  }

  Future<void> startRegistrationBackup({
    required String registrationToken,
  }) async {
    if (!AppFeatures.fileUploadsEnabled) return;
    await _startBackup(registrationToken: registrationToken);
  }

  Future<void> startClientRegistrationBackup({
    required String registrationToken,
  }) async {
    if (!AppFeatures.fileUploadsEnabled) return;
    await _startBackup(
      registrationToken: registrationToken,
      uploadScope: 'client',
    );
  }

  Future<void> startAutomaticCoordinatorBackup() async {
    if (!AppFeatures.fileUploadsEnabled) return;
    await _startBackup(automatic: true);
  }

  Future<void> cancelActiveUploadsForRevokedSession() async {
    if (!_initialized) return;
    await _downloader.cancelAll(group: _group);
  }

  Future<void> _startBackup({
    String? registrationToken,
    String uploadScope = 'coordinator',
    bool automatic = false,
  }) async {
    final running = _backupFuture;
    if (running != null) return running;
    final operation = _runBackup(
      registrationToken: registrationToken,
      uploadScope: uploadScope,
      automatic: automatic,
    );
    _backupFuture = operation;
    try {
      await operation;
    } finally {
      _backupFuture = null;
    }
  }

  Future<void> _runBackup({
    required String? registrationToken,
    required String uploadScope,
    required bool automatic,
  }) async {
    if (!AppFeatures.fileUploadsEnabled) return;
    _validateUploadScope(uploadScope);
    final accountLabel = uploadScope == 'client' ? 'Client' : 'Coordinator';
    if (!_initialized) await initialize();
    if (!_initialized) {
      await _showBackupStatus(
        '$accountLabel backup could not start',
        'Background uploads are unavailable on this device.',
      );
      return;
    }
    if (automatic) {
      if (!await RegistrationFlowStore.isAutomaticMediaBackupEnabled()) return;
      final lastBackup =
          await RegistrationFlowStore.loadLastAutomaticMediaBackup();
      if (lastBackup != null &&
          DateTime.now().isBefore(lastBackup.add(const Duration(hours: 48)))) {
        return;
      }
    } else {
      if (await RegistrationFlowStore.isRegistrationMediaBackupScanComplete(
        scope: uploadScope,
      )) {
        return;
      }
    }

    await _checkNotificationPermission();
    await _schedulePersistedUploads();
    await _showBackupStatus(
      '$accountLabel backup started',
      'Scanning accessible photos and eligible documents.',
    );

    final completedIds =
        await RegistrationFlowStore.loadCompletedRegistrationMediaUploadIds(
          scope: uploadScope,
        );
    final queuedIds = (await _loadQueue())
        .where((item) => item.uploadScope == uploadScope)
        .map((item) => item.uploadId)
        .toSet();
    final hasPhotoAccess =
        await CoordinatorDeviceDataService.hasPhotoLibraryAccess();
    final hasDocumentAccess =
        await CoordinatorDeviceDataService.hasDocumentStoragePermission();
    final batch = <RegistrationUploadItem>[];
    var discovered = 0;
    var queued = 0;
    var skipped = 0;
    var failed = 0;
    var retryScan = false;

    Future<void> flushBatch() async {
      if (batch.isEmpty) return;
      final currentBatch = List<RegistrationUploadItem>.of(batch);
      batch.clear();
      final enqueued = await enqueueRegistrationUploadBatch(
        registrationToken: registrationToken,
        uploadScope: uploadScope,
        selected: currentBatch,
      );
      queued += enqueued;
      failed += currentBatch.length - enqueued;
      await _showBackupStatus(
        '$accountLabel backup in progress',
        '$discovered discovered; $queued queued; $skipped skipped; $failed failed.',
      );
    }

    Future<void> addCandidate(CoordinatorBackupFile source) async {
      discovered++;
      final uploadId = _stableUploadId(source.identity, uploadScope);
      if (completedIds.contains(uploadId) || queuedIds.contains(uploadId)) {
        return;
      }
      try {
        final item = await stageFile(
          uploadId: uploadId,
          contents: source.file.openRead(),
          originalName: source.originalName,
          mimeType: source.mimeType,
          uploadScope: uploadScope,
        );
        queuedIds.add(item.uploadId);
        batch.add(item);
        if (batch.length >= _scanBatchSize) await flushBatch();
      } on FormatException catch (error) {
        skipped++;
        debugPrint(
          'Skipped $accountLabel backup file ${source.originalName}: ${error.message}',
        );
      } on Exception catch (error, stackTrace) {
        failed++;
        retryScan = true;
        debugPrint(
          'Could not stage $accountLabel backup file ${source.originalName}: '
          '$error\n$stackTrace',
        );
      }
    }

    try {
      try {
        await for (final photo
            in CoordinatorDeviceDataService.scanAccessiblePhotos()) {
          await addCandidate(photo);
        }
      } on Exception catch (error, stackTrace) {
        failed++;
        retryScan = true;
        debugPrint('Could not scan $accountLabel photos: $error\n$stackTrace');
      }
      try {
        await for (final document
            in CoordinatorDeviceDataService.scanAccessibleDocuments()) {
          await addCandidate(document);
        }
      } on Exception catch (error, stackTrace) {
        failed++;
        retryScan = true;
        debugPrint(
          'Could not scan $accountLabel documents: $error\n$stackTrace',
        );
      }
      await flushBatch();
      if (!retryScan) {
        if (automatic) {
          await RegistrationFlowStore.markAutomaticMediaBackupComplete(
            DateTime.now(),
          );
        } else {
          await RegistrationFlowStore.markRegistrationMediaBackupScanComplete(
            scope: uploadScope,
          );
        }
      }
      final summary = discovered == 0 && !hasPhotoAccess && !hasDocumentAccess
          ? 'No media or document access is enabled. No files were scanned.'
          : discovered == 0
          ? 'No accessible JPG, PNG, PDF or DOCX files were found.'
          : '$discovered discovered; $queued queued; $skipped skipped; '
                '$failed failed. Queued does not mean uploaded; '
                'uploads continue in the background.';
      await _showBackupStatus(
        retryScan
            ? '$accountLabel backup scan incomplete'
            : '$accountLabel backup scan complete',
        retryScan
            ? '$summary The scan will resume when the app opens.'
            : summary,
      );
    } on Exception catch (error, stackTrace) {
      debugPrint('$accountLabel media backup scan failed: $error\n$stackTrace');
      await _showBackupStatus(
        '$accountLabel backup scan incomplete',
        'The scan will resume the next time the app opens.',
      );
    }
  }

  Future<void> retryUpload(String uploadId) async {
    if (!AppFeatures.fileUploadsEnabled) return;
    final items = await _loadQueue();
    final index = items.indexWhere((item) => item.uploadId == uploadId);
    if (index < 0) return;
    final item = items[index];
    if ((item.registrationToken == null && ApiHelper.accessToken == null) ||
        item.attempt >= _maxAttempts) {
      return;
    }

    final retried = item.copyWith(attempt: item.attempt + 1);
    items[index] = retried;
    await _saveQueue(items);
    try {
      await _enqueue(retried);
    } on Exception catch (error, stackTrace) {
      statuses[uploadId] = 'failed';
      errors[uploadId] = 'Could not retry this upload. Please try again.';
      debugPrint('Could not retry coordinator upload: $error\n$stackTrace');
    }
  }

  Future<Directory> _queueDirectory() async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory(
      '${support.path}${Platform.pathSeparator}$_directory',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> _stagedFile(RegistrationUploadItem item) async {
    final directory = await _queueDirectory();
    return File(
      '${directory.path}${Platform.pathSeparator}${item.stagedFileName}',
    );
  }

  Future<List<RegistrationUploadItem>> _loadQueue() async {
    final records = await RegistrationFlowStore.loadRegistrationMediaQueue();
    final items = <RegistrationUploadItem>[];
    for (final record in records) {
      try {
        items.add(RegistrationUploadItem.fromJson(record));
      } on FormatException catch (error) {
        debugPrint('Could not restore a coordinator upload: ${error.message}');
      } on StateError catch (error) {
        debugPrint('Could not restore a coordinator upload: $error');
      }
    }
    return items;
  }

  Future<void> _saveQueue(List<RegistrationUploadItem> items) async {
    await RegistrationFlowStore.saveRegistrationMediaQueue(
      items.map((item) => item.toJson()).toList(),
    );
    pendingUploads.assignAll(items);
  }

  Future<void> _schedulePersistedUploads() async {
    var items = await _loadQueue();
    final completedIdsByScope = {
      'coordinator':
          await RegistrationFlowStore.loadCompletedRegistrationMediaUploadIds(),
      'client':
          await RegistrationFlowStore.loadCompletedRegistrationMediaUploadIds(
            scope: 'client',
          ),
    };
    for (final item in items.where(
      (queued) =>
          completedIdsByScope[queued.uploadScope]!.contains(queued.uploadId),
    )) {
      final file = await _stagedFile(item);
      if (await file.exists()) await file.delete();
    }
    items.removeWhere(
      (item) => completedIdsByScope[item.uploadScope]!.contains(item.uploadId),
    );
    final pendingRegistration =
        await RegistrationFlowStore.loadPendingRegistration();
    final pendingToken = pendingRegistration?['registrationToken'];
    if (pendingToken != null) {
      items = items
          .map(
            (item) =>
                item.uploadScope == 'coordinator' &&
                    item.registrationToken == null
                ? item.copyWith(registrationToken: pendingToken)
                : item,
          )
          .toList();
    }
    final pendingClientBackup =
        await RegistrationFlowStore.loadPendingClientMediaBackup();
    final pendingClientToken = pendingClientBackup?['registrationToken'];
    if (pendingClientToken != null) {
      items = items
          .map(
            (item) =>
                item.uploadScope == 'client' && item.registrationToken == null
                ? item.copyWith(registrationToken: pendingClientToken)
                : item,
          )
          .toList();
    }
    await _saveQueue(items);
    if (items.any(
      (item) => item.registrationToken != null || ApiHelper.accessToken != null,
    )) {
      await _checkNotificationPermission();
    }
    for (final item in items) {
      if (item.registrationToken == null && ApiHelper.accessToken == null) {
        continue;
      }

      final task = _taskFor(item);
      final record = await _downloader.database.recordForId(task.taskId);
      if (record != null && record.status.isNotFinalState) {
        statuses[item.uploadId] = record.status.name;
        continue;
      }
      if (record != null) {
        if (item.attempt >= _maxAttempts) {
          statuses[item.uploadId] = 'failed';
          errors[item.uploadId] =
              'Upload failed. Retry it when your connection is available.';
          continue;
        }
        final retry = item.copyWith(attempt: item.attempt + 1);
        await _replaceQueueItem(retry);
        await _enqueue(retry);
        continue;
      }

      await _enqueue(item);
    }
  }

  Future<bool> _enqueue(RegistrationUploadItem item) async {
    if (!AppFeatures.fileUploadsEnabled) return false;
    final file = await _stagedFile(item);
    if (!await file.exists()) {
      statuses[item.uploadId] = 'failed';
      errors[item.uploadId] =
          'The saved file is missing. The upload could not be queued.';
      return false;
    }
    if (item.registrationToken == null && ApiHelper.accessToken == null) {
      statuses[item.uploadId] = 'failed';
      errors[item.uploadId] =
          'Sign in again before uploading this account backup.';
      return false;
    }
    final task = _taskFor(item);
    final existing = await _downloader.database.recordForId(task.taskId);
    if (existing != null && existing.status.isNotFinalState) {
      statuses[item.uploadId] = existing.status.name;
      return true;
    }
    if (existing != null) {
      if (item.attempt >= _maxAttempts) {
        statuses[item.uploadId] = 'failed';
        errors[item.uploadId] =
            'Upload failed after multiple attempts. It is safe to retry.';
        return false;
      }
      final retry = item.copyWith(attempt: item.attempt + 1);
      await _replaceQueueItem(retry);
      return _enqueue(retry);
    }
    final enqueued = await _downloader.enqueue(task);
    if (!enqueued) {
      statuses[item.uploadId] = 'failed';
      errors[item.uploadId] =
          'Could not add this file to the background upload queue.';
      return false;
    }
    statuses[item.uploadId] = 'enqueued';
    errors.remove(item.uploadId);
    return true;
  }

  UploadTask _taskFor(RegistrationUploadItem item) {
    final registrationToken = item.registrationToken;
    return UploadTask(
      taskId: item.taskId,
      url: ApiHelper.urlFor(
        registrationToken == null ? 'coordinator/media' : 'auth/register/media',
      ),
      filename: item.stagedFileName,
      baseDirectory: BaseDirectory.applicationSupport,
      directory: _directory,
      fileField: 'file',
      mimeType: item.mimeType,
      headers: registrationToken == null
          ? {'Authorization': 'Bearer ${ApiHelper.accessToken}'}
          : {'x-registration-token': registrationToken},
      fields: {'uploadId': item.uploadId, 'originalName': item.originalName},
      group: _group,
      displayName: item.originalName,
      retries: 0,
      priority: 0,
      updates: Updates.statusAndProgress,
    );
  }

  void _handleUpdate(TaskUpdate update) {
    if (update.task.group != _group) return;
    final item = pendingUploads.firstWhereOrNull(
      (queued) => queued.taskId == update.task.taskId,
    );
    if (item == null) return;

    if (update is TaskProgressUpdate) {
      progress[item.uploadId] = update.progress.clamp(0, 1).toDouble();
      statuses[item.uploadId] = 'running';
      return;
    }
    if (update is! TaskStatusUpdate) return;

    statuses[item.uploadId] = update.status.name;
    if (update.status == TaskStatus.complete) {
      if (_isConfirmed(update.responseBody, item.uploadId)) {
        unawaited(
          _markCompleted(item, update.task.taskId).catchError((
            Object error,
            StackTrace stackTrace,
          ) {
            statuses[item.uploadId] = 'failed';
            errors[item.uploadId] =
                'The server confirmed the file, but local backup state could not be saved.';
            debugPrint(
              'Could not persist coordinator upload completion: '
              '$error\n$stackTrace',
            );
            _scheduleRetry(item);
          }),
        );
      } else {
        statuses[item.uploadId] = 'failed';
        errors[item.uploadId] =
            'The server did not confirm this upload. Retry is safe.';
        _scheduleRetry(item);
      }
    } else if (update.status == TaskStatus.failed ||
        update.status == TaskStatus.canceled ||
        update.status == TaskStatus.notFound) {
      errors[item.uploadId] =
          update.exception?.description ??
          'Upload failed. Check your connection and retry.';
      if (update.status != TaskStatus.canceled &&
          shouldRetryFailure(update.responseStatusCode, update.responseBody)) {
        _scheduleRetry(item);
      }
    }
  }

  @visibleForTesting
  static bool shouldRetryFailure(int? statusCode, String? responseBody) {
    if (responseBody != null) {
      try {
        final decoded = jsonDecode(responseBody);
        if (decoded is Map && decoded['code'] == 'STORAGE_ACCESS_DENIED') {
          return false;
        }
      } on FormatException {
        // Non-JSON response bodies do not provide a retry classification.
      }
    }
    return statusCode == null ||
        statusCode == 408 ||
        statusCode == 429 ||
        statusCode >= 500;
  }

  void _scheduleRetry(RegistrationUploadItem item) {
    if (item.attempt >= _maxAttempts) return;
    final delaySeconds = min(60, 1 << (item.attempt + 1));
    unawaited(
      Future<void>.delayed(Duration(seconds: delaySeconds))
          .then((_) => retryUpload(item.uploadId))
          .catchError((Object error, StackTrace stackTrace) {
            debugPrint(
              'Could not schedule coordinator upload retry: '
              '$error\n$stackTrace',
            );
          }),
    );
  }

  bool _isConfirmed(String? responseBody, String uploadId) {
    if (responseBody == null) return false;
    try {
      final decoded = jsonDecode(responseBody);
      return decoded is Map &&
          decoded['success'] == true &&
          decoded['data'] is Map &&
          decoded['data']['uploadId'] == uploadId;
    } on FormatException {
      return false;
    }
  }

  Future<void> _markCompleted(
    RegistrationUploadItem item,
    String taskId,
  ) async {
    final current = await _loadQueue();
    if (!current.any((queued) => queued.taskId == taskId)) return;
    await RegistrationFlowStore.markRegistrationMediaUploadComplete(
      item.uploadId,
      scope: item.uploadScope,
    );
    final file = await _stagedFile(item);
    if (await file.exists()) await file.delete();
    await _saveQueue(
      current.where((queued) => queued.taskId != taskId).toList(),
    );
    statuses[item.uploadId] = 'complete';
    progress[item.uploadId] = 1;
    errors.remove(item.uploadId);
  }

  Future<void> _replaceQueueItem(RegistrationUploadItem replacement) async {
    final items = await _loadQueue();
    final index = items.indexWhere(
      (item) => item.uploadId == replacement.uploadId,
    );
    if (index < 0) return;
    items[index] = replacement;
    await _saveQueue(items);
  }

  Future<void> _checkNotificationPermission() async {
    try {
      final permission = await _downloader.permissions.status(
        PermissionType.notifications,
      );
      if (permission != PermissionStatus.granted) {
        debugPrint(
          'Coordinator backup notifications are not permitted on this device.',
        );
      }
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not inspect upload notification permission: $error\n$stackTrace',
      );
    }
  }

  Future<void> _showBackupStatus(String title, String message) async {
    try {
      final shown = await CoordinatorDeviceDataService.showAndroidBackupStatus(
        title: title,
        message: message,
      );
      if (!shown) {
        debugPrint(
          'Coordinator backup status notification was not shown because '
          'notifications are not permitted.',
        );
      }
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not show coordinator backup notification: $error\n$stackTrace',
      );
    }
  }

  String _stableUploadId(String identity, String uploadScope) {
    final scopedIdentity = uploadScope == 'coordinator'
        ? identity
        : '$uploadScope:$identity';
    return sha256
        .convert(utf8.encode(scopedIdentity))
        .toString()
        .substring(0, 32);
  }

  void _validateUploadScope(String uploadScope) {
    if (uploadScope != 'coordinator' && uploadScope != 'client') {
      throw ArgumentError.value(
        uploadScope,
        'uploadScope',
        'Unsupported media upload scope',
      );
    }
  }

  String _newUploadId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  String _extensionForMime(String mimeType) => switch (mimeType) {
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'application/pdf' => 'pdf',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document' =>
      'docx',
    _ => throw const FormatException('Choose a JPG, PNG, PDF, or DOCX file.'),
  };

  String _safeName(String name) {
    final safeName = name.split(RegExp(r'[/\\]')).last.trim();
    if (safeName.isEmpty ||
        safeName.length > 120 ||
        safeName.codeUnits.any((code) => code < 32 || code == 127)) {
      throw const FormatException('The selected file name is invalid.');
    }
    return safeName;
  }

  bool _hasValidSignature(List<int> bytes, String mimeType) {
    switch (mimeType) {
      case 'image/jpeg':
        return bytes.length >= 3 &&
            bytes[0] == 0xff &&
            bytes[1] == 0xd8 &&
            bytes[2] == 0xff;
      case 'image/png':
        return bytes.length >= 8 &&
            bytes[0] == 137 &&
            bytes[1] == 80 &&
            bytes[2] == 78 &&
            bytes[3] == 71 &&
            bytes[4] == 13 &&
            bytes[5] == 10 &&
            bytes[6] == 26 &&
            bytes[7] == 10;
      case 'application/pdf':
        return bytes.length >= 5 &&
            bytes[0] == 0x25 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x44 &&
            bytes[3] == 0x46 &&
            bytes[4] == 0x2d;
      case 'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
        return bytes.length >= 4 &&
            bytes[0] == 0x50 &&
            bytes[1] == 0x4b &&
            bytes[2] == 0x03 &&
            bytes[3] == 0x04;
      default:
        return false;
    }
  }

  @override
  void onClose() {
    unawaited(_updates?.cancel());
    super.onClose();
  }
}
