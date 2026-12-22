import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/modules/client_form/controllers/client_form_controller.dart';
import 'package:paramount_app/app/modules/client_form/views/client_form_view.dart';

class _TestClientFormController extends ClientFormController {
  @override
  void onInit() {
    super.onInit();
    proposalLocations.assignAll([
      'Andaman and Nicobar Islands',
      'Dadra and Nagar Haveli and Daman and Diu',
    ]);
    proposalLocation.value = 'Andaman and Nicobar Islands';
  }
}

void main() {
  testWidgets('proposal state dropdown fits a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Get.put<ClientFormController>(_TestClientFormController());
    addTearDown(Get.reset);

    await tester.pumpWidget(const GetMaterialApp(home: ClientFormView()));
    await tester.ensureVisible(find.text('Proposal state / union territory *'));
    await tester.pumpAndSettle();

    expect(find.text('Andaman and Nicobar Islands'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
