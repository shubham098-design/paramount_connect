import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../data/models/company_credential_model.dart';
import '../../../../data/models/share_request_model.dart';

typedef ShareRequestSubmitter = Future<void> Function(String credentialKey);

class CredentialsController extends GetxController with WidgetsBindingObserver {
  final ShareRequestSubmitter _submitShareRequest;
  final bool _enableLiveUpdates;

  CredentialsController({
    ShareRequestSubmitter? submitShareRequest,
    bool enableLiveUpdates = true,
  }) : _submitShareRequest = submitShareRequest ?? _postShareRequest,
       _enableLiveUpdates = enableLiveUpdates;

  final credentials = <CompanyCredentialModel>[].obs;
  final requests = <ShareRequestModel>[].obs;
  final isLoading = true.obs;
  final activeRequestKeys = <String>{}.obs;
  final activeFileKey = RxnString();
  final errorMessage = ''.obs;
  StreamSubscription<String>? _liveSubscription;
  bool _loadInProgress = false;
  bool _reloadQueued = false;
  bool _hasLoaded = false;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    if (_enableLiveUpdates) _startLiveUpdates();
    unawaited(load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startLiveUpdates();
      unawaited(load());
    } else {
      unawaited(_liveSubscription?.cancel());
      _liveSubscription = null;
    }
  }

  @override
  void onClose() {
    _liveSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  void _startLiveUpdates() {
    _liveSubscription?.cancel();
    _liveSubscription =
        ApiHelper.streamGetSse('coordinator/share-requests/events').listen((
          event,
        ) {
          try {
            final decoded = jsonDecode(event);
            if (decoded is Map && decoded['items'] is List) {
              requests.assignAll(_parseRequests(decoded['items']));
              unawaited(load());
            }
          } catch (_) {
            // Keep the REST polling fallback active if SSE data is temporarily invalid.
          }
        }, onError: (_) {});
  }

  Future<void> load() async {
    if (_loadInProgress) {
      _reloadQueued = true;
      return;
    }
    _loadInProgress = true;
    if (!_hasLoaded) isLoading.value = true;
    errorMessage.value = '';
    try {
      final responses = await Future.wait([
        ApiHelper.get('coordinator/credentials'),
        ApiHelper.get('coordinator/share-requests?page=1&limit=100'),
      ]);
      credentials.assignAll(_parseCredentials(responses[0]['items']));
      requests.assignAll(_parseRequests(responses[1]['items']));
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } on FormatException catch (error) {
      errorMessage.value = error.message;
    } finally {
      _loadInProgress = false;
      _hasLoaded = true;
      isLoading.value = false;
      if (_reloadQueued) {
        _reloadQueued = false;
        unawaited(load());
      }
    }
  }

  Future<void> requestShare(CompanyCredentialModel credential) async {
    if (!credential.coordinatorCanRequest ||
        activeRequestKeys.contains(credential.key)) {
      return;
    }
    if (credential.requestStatus == 'pending') {
      AppFeedback.error('This request is already waiting for Admin approval.');
      return;
    }
    if (credential.requestStatus == 'approved') return;
    await _submitRequest(credential);
  }

  Future<void> _submitRequest(CompanyCredentialModel credential) async {
    activeRequestKeys.add(credential.key);
    try {
      await _submitShareRequest(credential.key);
      AppFeedback.success('Share request sent for Admin approval.');
      await load();
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      activeRequestKeys.remove(credential.key);
    }
  }

  static Future<void> _postShareRequest(String credentialKey) async {
    await ApiHelper.post(
      'coordinator/share-requests',
      body: {
        'items': [credentialKey],
      },
      retryOnUnauthorized: true,
    );
  }

  Future<void> openCredentialFile(CompanyCredentialModel credential) async {
    if (credential.requestStatus != 'approved' || !credential.hasFile) {
      AppFeedback.error('This document is not available yet.');
      return;
    }
    if (activeFileKey.value != null) return;

    activeFileKey.value = credential.key;
    try {
      final bytes = await ApiHelper.getBytes(
        'coordinator/credentials/${Uri.encodeComponent(credential.key)}/file',
      );
      final directory = await getTemporaryDirectory();
      final fileName = credential.fileName?.trim();
      final baseName = fileName?.split(RegExp(r'[/\\]')).last;
      var safeName =
          (baseName != null && baseName.isNotEmpty
                  ? baseName
                  : '${credential.key}.pdf')
              .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
      if (safeName == '.' || safeName == '..') {
        safeName = '${credential.key}.pdf';
      }
      final localDirectory = Directory(
        '${directory.path}${Platform.pathSeparator}coordinator_credentials',
      );
      await localDirectory.create(recursive: true);
      final localFile = File(
        '${localDirectory.path}${Platform.pathSeparator}$safeName',
      );
      await localFile.writeAsBytes(bytes, flush: true);

      final mimeType = credential.mimeType?.isNotEmpty == true
          ? credential.mimeType!
          : safeName.endsWith('.pdf')
          ? 'application/pdf'
          : 'application/octet-stream';
      final result = await OpenFilex.open(localFile.path, type: mimeType);
      if (result.type == ResultType.noAppToOpen) {
        AppFeedback.error('No app is available to preview this document.');
      } else if (result.type != ResultType.done) {
        AppFeedback.error('Could not preview this document.');
      }
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not open company credential: $error\n$stackTrace');
      AppFeedback.error('Could not open this document. Please try again.');
    } finally {
      activeFileKey.value = null;
    }
  }

  List<CompanyCredentialModel> _parseCredentials(Object? rawItems) {
    if (rawItems is! List) {
      throw const FormatException(
        'The server returned invalid company information',
      );
    }
    return rawItems.map((item) {
      if (item is! Map) {
        throw const FormatException(
          'The server returned an invalid credential',
        );
      }
      return CompanyCredentialModel.fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }

  List<ShareRequestModel> _parseRequests(Object? rawItems) {
    if (rawItems is! List) {
      throw const FormatException('The server returned invalid share requests');
    }
    return rawItems.map((item) {
      if (item is! Map) {
        throw const FormatException(
          'The server returned an invalid share request',
        );
      }
      return ShareRequestModel.fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }
}
