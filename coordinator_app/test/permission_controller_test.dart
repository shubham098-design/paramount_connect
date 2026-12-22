import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/modules/coordinator_dashboard/controllers/permission_controller.dart';

void main() {
  test('requires contacts and both location permissions before continuing', () {
    final controller = PermissionController(enforcementEnabled: false);

    expect(controller.allGranted, isFalse);

    controller.statuses[PermType.contacts] = PermStatus.granted;
    expect(controller.allGranted, isFalse);

    controller.statuses[PermType.location] = PermStatus.granted;
    expect(controller.allGranted, isFalse);

    controller.statuses[PermType.liveLocation] = PermStatus.granted;
    expect(controller.allGranted, isTrue);
  });

  test('live location permission is required', () {
    final controller = PermissionController(enforcementEnabled: false);
    controller.statuses[PermType.contacts] = PermStatus.granted;
    controller.statuses[PermType.location] = PermStatus.granted;
    controller.statuses[PermType.liveLocation] = PermStatus.denied;

    expect(controller.applicablePermissions, contains(PermType.liveLocation));
    expect(controller.permissionCount, 3);
    expect(controller.allGranted, isFalse);
  });
}
