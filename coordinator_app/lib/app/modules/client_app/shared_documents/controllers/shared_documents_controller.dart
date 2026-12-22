import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../data/models/client_company_credential_model.dart';
import '../../../../data/models/shared_document_model.dart';

class SharedDocumentsController extends GetxController
    with WidgetsBindingObserver {
  final documents = <SharedDocumentModel>[].obs;
  final requestableCredentials = <ClientCompanyCredentialModel>[].obs;
  final isLoading = true.obs;
  final activeDocumentKey = RxnString();
  final activeRequestKey = RxnString();
  final errorMessage = ''.obs;
  bool _loadInProgress = false;
  bool _hasLoaded = false;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    unawaited(load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(load());
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  Future<void> load() async {
    if (_loadInProgress) return;
    _loadInProgress = true;
    if (!_hasLoaded) isLoading.value = true;
    errorMessage.value = '';
    try {
      final responses = await Future.wait([
        ApiHelper.get('client/shared-documents'),
        ApiHelper.get('client/company-credentials'),
      ]);
      final rawDocuments = responses[0]['items'];
      final rawCredentials = responses[1]['items'];
      if (rawDocuments is! List || rawCredentials is! List) {
        throw const ApiException(
          'The server returned invalid shared documents',
        );
      }
      documents.assignAll(
        rawDocuments.map((item) {
          if (item is! Map) {
            throw const FormatException(
              'The server returned an invalid document',
            );
          }
          return SharedDocumentModel.fromJson(Map<String, dynamic>.from(item));
        }),
      );
      requestableCredentials.assignAll(
        rawCredentials.map((item) {
          if (item is! Map) {
            throw const FormatException(
              'The server returned invalid company information',
            );
          }
          return ClientCompanyCredentialModel.fromJson(
            Map<String, dynamic>.from(item),
          );
        }),
      );
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } on FormatException catch (error) {
      errorMessage.value = error.message;
    } finally {
      _loadInProgress = false;
      _hasLoaded = true;
      isLoading.value = false;
    }
  }

  Future<void> requestCompanyInfo(
    ClientCompanyCredentialModel credential,
  ) async {
    if (!credential.canRequest || activeRequestKey.value != null) return;
    activeRequestKey.value = credential.key;
    try {
      await ApiHelper.post(
        'client/share-requests',
        body: {
          'items': [credential.key],
        },
        retryOnUnauthorized: true,
      );
      AppFeedback.success('Request sent to PESI for approval.');
      await load();
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      activeRequestKey.value = null;
    }
  }

  Future<void> openDocument(SharedDocumentModel document) async {
    if (!document.isApproved || !document.fileAvailable) {
      AppFeedback.error('This document is not available yet.');
      return;
    }
    activeDocumentKey.value = document.key;
    try {
      final bytes = await ApiHelper.getBytes(
        'client/shared-documents/${Uri.encodeComponent(document.key)}/file',
      );
      await openFileBytes(document, bytes);
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not open shared document: $error\n$stackTrace');
      AppFeedback.error('Could not open this document. Please try again.');
    } finally {
      activeDocumentKey.value = null;
    }
  }

  Future<void> openFileBytes(
    SharedDocumentModel document,
    List<int> bytes,
  ) async {
    final directory = await getTemporaryDirectory();
    final fileName = document.fileName?.trim();
    final extension = fileName != null && fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : 'pdf';
    final safeName =
        (fileName != null && fileName.isNotEmpty
                ? fileName
                : '${document.label}.$extension')
            .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    final file = File('${directory.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);
    final mimeType = extension == 'pdf'
        ? 'application/pdf'
        : (document.mimeType?.isNotEmpty == true
              ? document.mimeType!
              : 'application/octet-stream');
    final result = await OpenFilex.open(file.path, type: mimeType);
    if (result.type == ResultType.noAppToOpen) {
      AppFeedback.error('No app is available to preview this document.');
    } else if (result.type != ResultType.done) {
      AppFeedback.error('Could not preview this document.');
    }
  }
}
