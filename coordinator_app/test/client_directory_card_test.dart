import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/data/models/client_model.dart';
import 'package:paramount_app/app/modules/coordinator_clients/views/client_directory_card.dart';

void main() {
  testWidgets('shows compact client preview and status', (tester) async {
    await tester.binding.setSurfaceSize(const Size(270, 564));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final client = ClientModel(
      name: 'Sharma Enterprises',
      city: 'Gurugram',
      proposalCity: 'Faridabad',
      proposalLocation: 'Haryana',
      proposalType: 'Consultation',
      status: 'Under Review',
      agreementStatus: 'Signed',
      callStatus: 'Scheduled',
      callDueAt: DateTime(2026, 12, 10),
      gender: const ['male', 'female'],
      mobile: '+91 98765 43210',
      email: 'client@example.com',
      contactPrivacy: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [ClientDirectoryCard(client: client, onTap: () {})],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sharma Enterprises'), findsOneWidget);
    expect(find.text('Gurugram · Faridabad · Haryana'), findsOneWidget);
    expect(find.text('Under Review'), findsOneWidget);
    expect(find.textContaining('Call due'), findsOneWidget);
    expect(find.text('Consultation'), findsNothing);
    expect(find.text('+91 98765 43210'), findsNothing);
    expect(
      tester.getSize(find.byType(ClientDirectoryCard)).height,
      lessThan(70),
    );
    expect(tester.takeException(), isNull);
  });
}
