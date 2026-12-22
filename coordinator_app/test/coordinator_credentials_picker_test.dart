import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/data/models/company_credential_model.dart';
import 'package:paramount_app/app/modules/coordinator_home/credentials/controllers/credentials_controller.dart';
import 'package:paramount_app/app/modules/coordinator_home/credentials/views/credentials_view.dart';

class _TestCredentialsController extends CredentialsController {
  _TestCredentialsController({
    required ShareRequestSubmitter submitShareRequest,
  }) : super(submitShareRequest: submitShareRequest, enableLiveUpdates: false);

  @override
  Future<void> load() async {}
}

void main() {
  testWidgets('share request submits for coordinator without a client picker', (
    tester,
  ) async {
    String? requestedKey;
    final controller = Get.put<CredentialsController>(
      _TestCredentialsController(
        submitShareRequest: (key) async => requestedKey = key,
      ),
    );
    const credential = CompanyCredentialModel(
      key: 'gst',
      label: 'Company GST',
      value: '****1234',
      coordinatorCanRequest: true,
      hasFile: true,
    );
    addTearDown(Get.reset);

    await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
    await controller.requestShare(credential);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();

    expect(requestedKey, 'gst');
    expect(find.text('Choose a client'), findsNothing);
  });

  testWidgets('request status and loading indicators are per credential', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final requestCompleters = {
      'gst': Completer<void>(),
      'pan': Completer<void>(),
    };
    final controller = Get.put<CredentialsController>(
      _TestCredentialsController(
        submitShareRequest: (key) => requestCompleters[key]!.future,
      ),
    );
    controller.credentials.assignAll(const [
      CompanyCredentialModel(
        key: 'gst',
        label: 'Company GST',
        value: '',
        coordinatorCanRequest: true,
        hasFile: true,
      ),
      CompanyCredentialModel(
        key: 'pan',
        label: 'Company PAN',
        value: '',
        coordinatorCanRequest: true,
        hasFile: true,
        requestStatus: 'rejected',
      ),
    ]);
    addTearDown(Get.reset);

    await tester.pumpWidget(const GetMaterialApp(home: CredentialsView()));
    await tester.pumpAndSettle();

    expect(find.text('Not provided'), findsNothing);
    expect(find.text('Request access'), findsOneWidget);
    expect(find.text('Request again'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Request access'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Request again'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Request again'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
