import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/modules/coordinator_dashboard/controllers/permission_controller.dart';
import 'package:paramount_app/app/modules/coordinator_dashboard/views/coordinator_permission_page.dart';

void main() {
  testWidgets('offers sharing after background access is already allowed', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(Get.reset);

    final controller = _TestPermissionController();
    controller.statuses[PermType.contacts] = PermStatus.granted;
    controller.statuses[PermType.location] = PermStatus.granted;
    controller.statuses[PermType.liveLocation] = PermStatus.granted;

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: BindingsBuilder(
          () => Get.put<PermissionController>(controller, permanent: true),
        ),
        home: const CoordinatorPermissionPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(find.text('Start sharing'), findsOneWidget);
  });

  testWidgets('renders permission choices at a compact screen size', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(Get.reset);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: BindingsBuilder(
          () => Get.put<PermissionController>(
            _TestPermissionController(),
            permanent: true,
          ),
        ),
        home: const CoordinatorPermissionPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Permissions needed'), findsOneWidget);
    expect(find.text('Contacts'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(find.text('Live location sharing'), findsOneWidget);
    expect(
      find.text(
        'Starts sharing now or at coordinator login. Turn it off anytime in Profile.',
      ),
      findsOneWidget,
    );
    expect(find.text('Allow'), findsWidgets);
  });
}

class _TestPermissionController extends PermissionController {
  _TestPermissionController() : super(enforcementEnabled: false);
}
