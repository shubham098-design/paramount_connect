import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/modules/coordinator_dashboard/controllers/coordinator_dashboard_controller.dart';

void main() {
  test('system back from profile selects home instead of popping the app', () {
    final controller = CoordinatorDashboardController();
    controller.changeTab(2);

    expect(controller.handleSystemBack(), isFalse);
    expect(controller.selectedTab.value, 0);
    expect(controller.handleSystemBack(), isTrue);
  });

  test('opening the clients tab keeps it available when switching tabs', () {
    final controller = CoordinatorDashboardController();

    controller.changeTab(1);
    expect(controller.selectedTab.value, 1);
    expect(controller.clientsTabOpened.value, isTrue);

    controller.changeTab(2);
    expect(controller.clientsTabOpened.value, isTrue);
  });
}
