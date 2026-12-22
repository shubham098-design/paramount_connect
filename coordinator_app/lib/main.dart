import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'app/core/network/api_helper.dart';
import 'app/core/controllers/session_invalidation_controller.dart';
import 'app/core/config/app_features.dart';
import 'app/core/services/coordinator_auto_sync_service.dart';
import 'app/core/services/coordinator_media_upload_service.dart';
import 'app/core/storage/registration_flow_store.dart';
import 'app/core/theme/app_theme.dart';
import 'app/core/widgets/startup_permission_gate.dart';
import 'app/modules/coordinator_dashboard/controllers/permission_controller.dart';
import 'app/routes/app_pages.dart';
import 'app/routes/app_routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final role = await ApiHelper.restoreSessionRole();
  try {
    await CoordinatorAutoSyncService.initialize();
  } on Exception catch (error, stackTrace) {
    debugPrint(
      'Could not initialize automatic media backup: $error\n$stackTrace',
    );
  }
  final mediaUploadService = CoordinatorMediaUploadService();
  await mediaUploadService.initialize();

  Get.put(mediaUploadService, permanent: true);
  if (AppFeatures.fileUploadsEnabled &&
      role == 'coordinator' &&
      await RegistrationFlowStore.isAutomaticMediaBackupEnabled()) {
    try {
      await CoordinatorAutoSyncService.setEnabled(true);
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not schedule automatic media backup: $error\n$stackTrace',
      );
    }
    unawaited(mediaUploadService.startAutomaticCoordinatorBackup());
  }
  final pendingRegistration = role == null
      ? await RegistrationFlowStore.loadPendingRegistration()
      : null;
  final pendingClientRegistration = role == null
      ? await RegistrationFlowStore.loadPendingClientRegistration()
      : null;
  final pendingToken = pendingRegistration?['registrationToken'];
  if (AppFeatures.fileUploadsEnabled && pendingToken != null) {
    unawaited(
      mediaUploadService.startRegistrationBackup(
        registrationToken: pendingToken,
      ),
    );
  }
  final registrationDraft = role == null && pendingRegistration == null
      ? await RegistrationFlowStore.loadDraft()
      : null;
  runApp(
    PesiApp(
      initialRoute: initialRouteForRole(
        role,
        hasPendingRegistration: pendingRegistration != null,
        hasPendingClientRegistration: pendingClientRegistration != null,
        hasRegistrationDraft: registrationDraft != null,
      ),
      showPermissionsOnStartup: shouldShowStartupPermissions(),
    ),
  );
}

class PesiApp extends StatefulWidget {
  final String initialRoute;
  final bool showPermissionsOnStartup;

  const PesiApp({
    super.key,
    this.initialRoute = AppRoutes.roleSelect,
    this.showPermissionsOnStartup = false,
  });

  @override
  State<PesiApp> createState() => _PesiAppState();
}

class _PesiAppState extends State<PesiApp> {
  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<SessionInvalidationController>()) {
      Get.put(SessionInvalidationController(), permanent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<PermissionController>()) {
      Get.put(
        PermissionController(
          enforcementEnabled: widget.showPermissionsOnStartup,
        ),
        permanent: true,
      );
    }
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Paramount Connect',
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      initialRoute: widget.initialRoute,
      defaultTransition: Transition.rightToLeftWithFade,
      transitionDuration: const Duration(milliseconds: 320),
      getPages: AppPages.pages,
      builder: widget.showPermissionsOnStartup
          ? (context, child) => StartupPermissionGate(
              enabled: true,
              child: child ?? const SizedBox.shrink(),
            )
          : null,
    );
  }
}

String initialRouteForRole(
  String? role, {
  bool hasPendingRegistration = false,
  bool hasPendingClientRegistration = false,
  bool hasRegistrationDraft = false,
}) {
  if (role == 'coordinator') return AppRoutes.coordinatorDashboard;
  if (role == 'client') return AppRoutes.clientHome;
  if (hasPendingRegistration) return AppRoutes.referralVerify;
  if (hasPendingClientRegistration) return AppRoutes.clientReferralVerify;
  if (hasRegistrationDraft) return AppRoutes.registration;
  return AppRoutes.roleSelect;
}

bool shouldShowStartupPermissions() => true;
