import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/data/models/coordinator_model.dart';
import 'package:paramount_app/app/modules/coordinator_home/id_card/controllers/id_card_controller.dart';
import 'package:paramount_app/app/modules/coordinator_home/id_card/views/id_card_view.dart';

class _TestIdCardController extends IdCardController {
  @override
  Future<void> load() async {}
}

void main() {
  testWidgets('shows only the ID card and its actions', (tester) async {
    final controller = Get.put<IdCardController>(_TestIdCardController());
    controller.coordinator.value = CoordinatorModel(
      name: 'Test Coordinator',
      id: 'PESI-123',
      email: 'coordinator@example.com',
      mobile: '9876543210',
      homeBase: 'Delhi',
      bloodGroup: 'A+',
      status: 'Active',
      referralCode: 'REF123',
      approvedStates: const ['Delhi', 'Haryana'],
      city: 'Delhi',
      fatherName: '-',
      dateOfBirth: '-',
      gender: '-',
      maritalStatus: '-',
      emergencyContactNumber: '-',
      permanentAddress: '-',
      communicationAddress: '-',
    );
    controller.isLoading.value = false;
    addTearDown(Get.reset);

    await tester.pumpWidget(const GetMaterialApp(home: IdCardView()));
    await tester.pumpAndSettle();

    expect(find.text('Test Coordinator'), findsOneWidget);
    expect(find.text('Download ID Card'), findsOneWidget);
    expect(find.text('Share ID Card'), findsOneWidget);
    expect(find.text('Member since Jan 2024'), findsNothing);
    expect(find.text('Blood Group'), findsNothing);
    expect(find.text('Operating States'), findsNothing);
    expect(find.text('9876543210'), findsNothing);
    expect(find.text('coordinator@example.com'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
