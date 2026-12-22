import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/data/models/coordinator_document_model.dart';
import 'package:paramount_app/app/modules/coordinator_home/documents/controllers/documents_controller.dart';
import 'package:paramount_app/app/modules/coordinator_home/documents/views/documents_view.dart';

class _TestDocumentsController extends DocumentsController {
  @override
  Future<void> load() async {}
}

void main() {
  testWidgets('coordinator can see upload action for a missing document', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = Get.put<DocumentsController>(_TestDocumentsController());
    controller.documents.assignAll(const [
      CoordinatorDocumentModel(type: 'signed_agreement', status: 'missing'),
    ]);
    addTearDown(Get.reset);

    await tester.pumpWidget(const GetMaterialApp(home: DocumentsView()));
    await tester.pumpAndSettle();

    expect(find.text('Upload missing document'), findsOneWidget);
    expect(
      find.text('Document uploads are temporarily disabled.'),
      findsNothing,
    );
  });
}
