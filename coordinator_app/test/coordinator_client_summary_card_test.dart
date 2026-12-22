import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/data/models/client_model.dart';
import 'package:paramount_app/app/modules/coordinator_dashboard/views/coordinator_client_summary_card.dart';

void main() {
  testWidgets('shows compact client location, call date and review status', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(270, 564));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final client = ClientModel(
      name: 'Shivam Sharma',
      city: 'Muzaffarnagar',
      proposalCity: 'Meerut',
      proposalLocation: 'Uttar Pradesh',
      status: 'Under Review',
      gender: const ['Female'],
      agreementStatus: 'Pending',
      callStatus: 'Scheduled',
      callDueAt: DateTime(2026, 12, 17),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              CoordinatorClientSummaryCard(client: client, onTap: () {}),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Shivam Sharma'), findsOneWidget);
    expect(
      find.text('Muzaffarnagar · Meerut · Uttar Pradesh · Call due 17 Dec'),
      findsOneWidget,
    );
    expect(find.text('Under Review'), findsOneWidget);
    expect(find.text('Female'), findsNothing);
    expect(
      tester.getSize(find.byType(CoordinatorClientSummaryCard)).height,
      lessThan(80),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses safe defaults when older clients have no workflow status', (
    tester,
  ) async {
    final client = ClientModel(
      name: 'Older Client',
      city: 'Jaipur',
      proposalCity: 'Jaipur',
      proposalLocation: 'Rajasthan',
      status: 'Under Review',
      agreementStatus: null,
      callStatus: null,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CoordinatorClientSummaryCard(client: client, onTap: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Jaipur · Rajasthan · Call Pending'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
