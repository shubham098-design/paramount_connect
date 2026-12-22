import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/modules/client_app/proposal_details/models/client_proposal_data.dart';

void main() {
  test('maps Mongo-backed proposal and call fields', () {
    final proposal = ClientProposalData.fromJson({
      'client': 'Asha Foods',
      'city': 'Jaipur',
      'proposalCity': 'Ajmer',
      'proposalLocation': 'Rajasthan',
      'proposalType': 'Consultation',
      'proposalStatus': 'under_review',
      'addedBy': {'name': 'Neha Sharma', 'coordinatorCode': 'CRD-1042'},
      'call': {
        'status': 'pending',
        'dueAt': '2026-11-24T00:00:00.000Z',
        'dueInDays': 3,
        'scheduledAt': null,
        'callSlotRequestedAt': null,
      },
    });

    expect(proposal.clientName, 'Asha Foods');
    expect(proposal.city, 'Jaipur');
    expect(proposal.proposalCity, 'Ajmer');
    expect(proposal.proposalLocation, 'Rajasthan');
    expect(proposal.proposalType, 'Consultation');
    expect(proposal.proposalStatus, 'under_review');
    expect(proposal.coordinatorName, 'Neha Sharma');
    expect(proposal.coordinatorCode, 'CRD-1042');
    expect(proposal.dueAt, DateTime.parse('2026-11-24T00:00:00.000Z'));
    expect(proposal.dueInDays, 3);
    expect(proposal.callSlotRequestedAt, isNull);
  });

  test('rejects proposal responses without a client name', () {
    expect(
      () => ClientProposalData.fromJson({'addedBy': {}, 'call': {}}),
      throwsFormatException,
    );
  });
}
