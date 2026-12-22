import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../config/app_features.dart';
import '../network/api_helper.dart';
import '../storage/registration_flow_store.dart';
import 'coordinator_media_upload_service.dart';

class CoordinatorAutoSyncService {
  static const taskName = 'coordinatorAutoSyncTask';
  static const _uniqueName = 'com.example.paramount_app.coordinatorAutoSync';
  static const interval = Duration(hours: 48);

  static Future<void> initialize() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    await Workmanager().initialize(coordinatorAutoSyncCallback);
    if (!AppFeatures.fileUploadsEnabled) {
      await Workmanager().cancelByUniqueName(_uniqueName);
    }
  }

  static Future<void> setEnabled(bool enabled) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    if (enabled && AppFeatures.fileUploadsEnabled) {
      await Workmanager().registerPeriodicTask(
        _uniqueName,
        taskName,
        frequency: interval,
        initialDelay: interval,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
    } else {
      await Workmanager().cancelByUniqueName(_uniqueName);
    }
  }

  static Future<bool> runBackgroundSync() async {
    try {
      if (!AppFeatures.fileUploadsEnabled) return true;
      if (!await RegistrationFlowStore.isAutomaticMediaBackupEnabled()) {
        return true;
      }
      final role = await ApiHelper.restoreSessionRole();
      if (role != 'coordinator') return true;

      final uploader = CoordinatorMediaUploadService();
      await uploader.initialize();
      await uploader.startAutomaticCoordinatorBackup();
      return true;
    } on Exception catch (error, stackTrace) {
      debugPrint('Automatic coordinator backup failed: $error\n$stackTrace');
      return false;
    }
  }
}

@pragma('vm:entry-point')
void coordinatorAutoSyncCallback() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    if (taskName != CoordinatorAutoSyncService.taskName &&
        taskName != 'com.example.paramount_app.coordinatorAutoSync') {
      return true;
    }
    return CoordinatorAutoSyncService.runBackgroundSync();
  });
}
