import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/core/widgets/startup_permission_gate.dart';
import 'package:paramount_app/app/modules/coordinator_dashboard/controllers/permission_controller.dart';
import 'package:paramount_app/app/modules/coordinator_dashboard/widgets/coordinator_loading_skeleton.dart';

void main() {
  tearDown(Get.reset);

  testWidgets('keeps the shimmer clear while startup permissions are checked', (
    tester,
  ) async {
    final permissionController = _PendingPermissionController();
    Get.put<PermissionController>(permissionController);

    await tester.pumpWidget(
      const MaterialApp(
        home: StartupPermissionGate(
          enabled: true,
          child: Scaffold(body: CoordinatorDashboardLoadingSkeleton()),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CoordinatorDashboardLoadingSkeleton), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(ModalBarrier), findsNWidgets(2));
    expect(
      tester.widget<ModalBarrier>(find.byType(ModalBarrier).last).color,
      Colors.transparent,
    );

    permissionController.check.complete();
    await tester.pump();
    await tester.pump();

    expect(find.byType(ModalBarrier), findsOneWidget);
  });
}

class _PendingPermissionController extends PermissionController {
  _PendingPermissionController() : super(enforcementEnabled: false);

  final check = Completer<void>();

  @override
  Future<void> refreshStatuses() => check.future;

  @override
  bool get allGranted => true;

  @override
  void openPermissionSheet() {}
}
