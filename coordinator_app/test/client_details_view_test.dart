import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/data/models/client_model.dart';
import 'package:paramount_app/app/modules/coordinator_clients/views/client_details_view.dart';
import 'package:paramount_app/app/routes/app_routes.dart';

void main() {
  final client = ClientModel(
    name: 'Sharma Enterprises',
    city: 'Gurugram',
    proposalCity: 'Manesar',
    proposalLocation: 'Haryana',
    proposalType: 'Consultation',
    status: 'Under Review',
    agreementStatus: 'Signed',
    callStatus: 'Scheduled',
    gender: const ['female'],
    mobile: '+91 98765 43210',
    email: 'client@example.com',
    contactPrivacy: true,
  );

  testWidgets('shows client details and opens the edit form', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/client-details-test',
        getPages: [
          GetPage(
            name: '/client-details-test',
            page: () => ClientDetailsView(client: client, index: 2),
          ),
          GetPage(
            name: AppRoutes.clientForm,
            page: () => const Scaffold(body: Text('Edit client form')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sharma Enterprises'), findsOneWidget);
    expect(find.text('Client information'), findsOneWidget);
    expect(find.text('Proposal city'), findsOneWidget);
    expect(find.text('Manesar'), findsOneWidget);
    expect(find.text('Proposal type'), findsOneWidget);
    expect(find.text('Consultation'), findsOneWidget);
    expect(find.text('Gender'), findsOneWidget);
    expect(find.text('Female'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('+91 98765 43210'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('+91 98765 43210'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('client@example.com'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('client@example.com'), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Edit client form'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
