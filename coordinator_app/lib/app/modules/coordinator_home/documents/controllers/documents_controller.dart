import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/config/app_features.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../data/models/coordinator_document_model.dart';

class DocumentsController extends GetxController {
  final documents = <CoordinatorDocumentModel>[].obs;
  final isLoading = true.obs;
  final isUploading = false.obs;
  final uploadingType = RxnString();
  final openingType = RxnString();
  final errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> load() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final response = await ApiHelper.get('coordinator/documents');
      final items = response['items'];
      if (items is! List) {
        throw const ApiException(
          'The server returned invalid coordinator documents',
        );
      }
      documents.assignAll(
        items.map((item) {
          if (item is! Map) {
            throw const FormatException(
              'The server returned an invalid coordinator document',
            );
          }
          return CoordinatorDocumentModel.fromJson(
            Map<String, dynamic>.from(item),
          );
        }),
      );
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } on FormatException catch (error) {
      errorMessage.value = error.message;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> uploadDocument(CoordinatorDocumentModel document) async {
    if (!AppFeatures.coordinatorDocumentUploadsEnabled) {
      AppFeedback.error('Document uploads are temporarily disabled.');
      return;
    }
    if (isUploading.value || !document.canUpload) return;
    final FilePickerResult? picked;
    try {
      picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'docx'],
        withReadStream: true,
      );
    } on PlatformException catch (error, stackTrace) {
      debugPrint('Android file picker failed: $error\n$stackTrace');
      AppFeedback.error(
        'Could not open the file picker: ${error.message ?? error.code}. '
        'Fully restart or reinstall the updated app, then try again.',
      );
      return;
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not open document picker: $error\n$stackTrace');
      AppFeedback.error(
        'Could not open the file picker. Fully restart the updated app and try again.',
      );
      return;
    }
    if (picked == null) return;
    if (picked.files.length != 1) {
      AppFeedback.error('Select one document at a time.');
      return;
    }
    final file = picked.files.single;
    final extension = file.extension?.toLowerCase();
    if (!{'pdf', 'docx'}.contains(extension)) {
      AppFeedback.error('Select a valid PDF or DOCX file.');
      return;
    }
    const maxFileSize = 5 * 1024 * 1024;
    if (file.size > maxFileSize) {
      AppFeedback.error('File size must be 5 MB or less.');
      return;
    }
    final stream = file.readStream;
    if (stream == null) {
      AppFeedback.error('Could not read the selected file. Please try again.');
      return;
    }

    final fileBytes = BytesBuilder(copy: false);
    var fileSize = 0;
    try {
      await for (final chunk in stream) {
        fileSize += chunk.length;
        if (fileSize > maxFileSize) {
          AppFeedback.error('File size must be 5 MB or less.');
          return;
        }
        fileBytes.add(chunk);
      }
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not read selected coordinator document: $error\n$stackTrace',
      );
      AppFeedback.error('Could not read the selected file. Please try again.');
      return;
    }
    final bytes = fileBytes.takeBytes();
    if (bytes.isEmpty) {
      AppFeedback.error('The selected file is empty.');
      return;
    }

    final mimeType = extension == 'pdf'
        ? 'application/pdf'
        : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    isUploading.value = true;
    uploadingType.value = document.type;
    try {
      final response = await ApiHelper.postMultipart(
        'coordinator/documents/${Uri.encodeComponent(document.type)}',
        bytes: Uint8List.fromList(bytes),
        fileName: file.name,
        mimeType: mimeType,
      );
      if (response['type'] != document.type ||
          response['status'] != 'uploaded') {
        throw const ApiException(
          'The server did not confirm the document upload',
        );
      }
      AppFeedback.success('${document.label} uploaded for review.');
      await load();
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not upload coordinator document: $error\n$stackTrace');
      AppFeedback.error('Could not upload this document. Please try again.');
    } finally {
      isUploading.value = false;
      uploadingType.value = null;
    }
  }

  Future<void> openDocument(CoordinatorDocumentModel document) async {
    if (openingType.value != null || document.fileName == null) return;
    final extension = document.fileName!.split('.').last.toLowerCase();
    if (!const {'pdf', 'docx'}.contains(extension)) {
      AppFeedback.error('This document has an unsupported file format.');
      return;
    }

    openingType.value = document.type;
    try {
      final bytes = await ApiHelper.getBytes(
        'coordinator/documents/${Uri.encodeComponent(document.type)}/file',
      );
      final directory = await getTemporaryDirectory();
      final localDirectory = Directory(
        '${directory.path}${Platform.pathSeparator}coordinator_documents',
      );
      await localDirectory.create(recursive: true);
      final localFile = File(
        '${localDirectory.path}${Platform.pathSeparator}${document.type}.$extension',
      );
      await localFile.writeAsBytes(bytes, flush: true);

      final mimeType = extension == 'pdf'
          ? 'application/pdf'
          : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      final result = await OpenFilex.open(localFile.path, type: mimeType);
      switch (result.type) {
        case ResultType.done:
          break;
        case ResultType.noAppToOpen:
          AppFeedback.error(
            'No app can open this file. Choose a PDF or DOCX viewer from the share menu.',
          );
          await SharePlus.instance.share(
            ShareParams(
              title: document.fileName!,
              files: [XFile(localFile.path, mimeType: mimeType)],
            ),
          );
          break;
        case ResultType.permissionDenied:
          AppFeedback.error('Permission denied while opening the document.');
          break;
        case ResultType.fileNotFound:
        case ResultType.error:
          AppFeedback.error(
            result.message.isEmpty
                ? 'Could not open this document.'
                : result.message,
          );
          break;
      }
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not open coordinator document: $error\n$stackTrace');
      AppFeedback.error('Could not open this document. Please try again.');
    } finally {
      openingType.value = null;
    }
  }
}
