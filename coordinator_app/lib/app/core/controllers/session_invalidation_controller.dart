import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../modules/client_app/client_home/controllers/client_home_controller.dart';
import '../../modules/coordinator_dashboard/controllers/coordinator_controller.dart';
import '../../modules/coordinator_dashboard/controllers/coordinator_dashboard_controller.dart';
import '../../routes/app_routes.dart';
import '../network/api_helper.dart';
import '../services/coordinator_auto_sync_service.dart';
import '../services/coordinator_media_upload_service.dart';
import '../utils/helpers.dart';

class SessionInvalidationController extends GetxController {
  static const _liveLocationChannel = MethodChannel('pesi/live_location');
  StreamSubscription<String?>? _subscription;
  bool _isHandlingInvalidation = false;

  @override
  void onInit() {
    super.onInit();
    _subscription = ApiHelper.sessionInvalidations.listen((role) {
      unawaited(_handleInvalidation(role));
    });
  }

  Future<void> _handleInvalidation(String? role) async {
    if (_isHandlingInvalidation) return;
    _isHandlingInvalidation = true;
    try {
      try {
        await ApiHelper.clearTokens();
      } on Exception catch (error, stackTrace) {
        debugPrint(
          'Could not clear the revoked session from device storage: '
          '$error\n$stackTrace',
        );
      }
      if (Platform.isAndroid) {
        try {
          await _liveLocationChannel.invokeMethod<void>('stop');
        } on Exception catch (error, stackTrace) {
          debugPrint(
            'Could not stop the native location service after access was revoked: '
            '$error\n$stackTrace',
          );
        }
      }
      if (role == 'coordinator') {
        if (Get.isRegistered<CoordinatorDashboardController>()) {
          try {
            await Get.find<CoordinatorDashboardController>()
                .handleSessionAccessRevoked();
          } on Exception catch (error, stackTrace) {
            debugPrint(
              'Could not stop coordinator session resources: '
              '$error\n$stackTrace',
            );
          }
        }
        if (Get.isRegistered<CoordinatorController>()) {
          Get.delete<CoordinatorController>(force: true);
        }
        try {
          await CoordinatorAutoSyncService.setEnabled(false);
        } on Exception catch (error, stackTrace) {
          debugPrint(
            'Could not stop coordinator background sync after access was revoked: '
            '$error\n$stackTrace',
          );
        }
        if (Get.isRegistered<CoordinatorMediaUploadService>()) {
          try {
            await Get.find<CoordinatorMediaUploadService>()
                .cancelActiveUploadsForRevokedSession();
          } on Exception catch (error, stackTrace) {
            debugPrint(
              'Could not cancel coordinator uploads after access was revoked: '
              '$error\n$stackTrace',
            );
          }
        }
      } else if (role == 'client' && Get.isRegistered<ClientHomeController>()) {
        try {
          await Get.find<ClientHomeController>().handleSessionAccessRevoked();
        } on Exception catch (error, stackTrace) {
          debugPrint(
            'Could not stop client session resources: $error\n$stackTrace',
          );
        }
      }

      Get.offAllNamed(AppRoutes.roleSelect);
      AppFeedback.error(
        'Your account was deactivated or removed. Contact your administrator.',
      );
    } finally {
      _isHandlingInvalidation = false;
    }
  }

  @override
  void onClose() {
    unawaited(_subscription?.cancel());
    super.onClose();
  }
}
