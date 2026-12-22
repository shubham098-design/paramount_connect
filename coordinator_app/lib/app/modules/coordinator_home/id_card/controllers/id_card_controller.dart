import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/storage/profile_photo_storage.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../data/models/coordinator_model.dart';

enum IdCardExportAction { download, share }

class IdCardController extends GetxController {
  final cardBoundaryKey = GlobalKey();
  final shareButtonKey = GlobalKey();
  final coordinator = Rxn<CoordinatorModel>();
  final profileImage = Rxn<File>();
  final isLoading = true.obs;
  final activeExport = Rxn<IdCardExportAction>();
  final errorMessage = ''.obs;

  bool get isExporting => activeExport.value != null;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final data = await ApiHelper.get('coordinator/id-card');
      coordinator.value = CoordinatorModel.fromJson(data);
      await _loadProfilePhoto(coordinator.value!);
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadProfilePhoto(CoordinatorModel coordinator) async {
    try {
      final path = await ProfilePhotoStorage.readPath(coordinator.id);
      File? cachedFile;
      if (path != null && path.isNotEmpty) {
        final file = File(path);
        if (await file.exists()) {
          cachedFile = file;
        } else {
          await ProfilePhotoStorage.clearPath(coordinator.id);
        }
      }

      if (!coordinator.hasProfilePhoto) {
        profileImage.value = cachedFile;
        return;
      }

      try {
        profileImage.value = await ProfilePhotoStorage.fetchFromServer(
          coordinator.id,
        );
      } on Exception catch (error, stackTrace) {
        debugPrint(
          'Could not fetch profile photo for ID card: $error\n$stackTrace',
        );
        profileImage.value = cachedFile;
      }
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not load profile photo for ID card: $error\n$stackTrace',
      );
    }
  }

  Future<void> download() async {
    if (isExporting || coordinator.value == null) return;
    activeExport.value = IdCardExportAction.download;
    try {
      final bytes = await _captureCard();
      final path = await FileSaver.instance.saveAs(
        name: _fileName,
        bytes: bytes,
        fileExtension: 'png',
        mimeType: MimeType.png,
      );
      if (path != null) AppFeedback.success('ID card saved successfully');
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not save ID card: $error\n$stackTrace');
      AppFeedback.error('Could not save ID card. Please try again.');
    } finally {
      activeExport.value = null;
    }
  }

  Future<void> share() async {
    final card = coordinator.value;
    if (isExporting || card == null) return;
    activeExport.value = IdCardExportAction.share;
    try {
      final bytes = await _captureCard();
      final renderObject = shareButtonKey.currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.hasSize) {
        throw Exception('Share button is not ready');
      }
      final result = await SharePlus.instance.share(
        ShareParams(
          title: 'PESI Digital ID Card',
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'image/png',
              name: '$_fileName.png',
            ),
          ],
          sharePositionOrigin:
              renderObject.localToGlobal(Offset.zero) & renderObject.size,
        ),
      );
      if (result.status == ShareResultStatus.success) {
        AppFeedback.success('ID card shared successfully');
      }
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not share ID card: $error\n$stackTrace');
      AppFeedback.error('Could not share ID card. Please try again.');
    } finally {
      activeExport.value = null;
    }
  }

  String get _fileName {
    final id = coordinator.value!.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return 'PESI_Digital_ID_$id';
  }

  Future<Uint8List> _captureCard() async {
    await WidgetsBinding.instance.endOfFrame;
    final renderObject = cardBoundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary || !renderObject.hasSize) {
      throw Exception('ID card is not ready to export');
    }
    final image = await renderObject.toImage(pixelRatio: 3);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw Exception('Could not render the ID card image');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }
}
