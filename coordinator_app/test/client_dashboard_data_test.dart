import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/modules/client_app/client_home/models/client_dashboard_data.dart';

void main() {
  test('maps client, coordinator, proposal, and timeline response data', () {
    final dashboard = ClientDashboardData.fromJson({
      'client': {'name': 'Asha Foods', 'city': 'Jaipur'},
      'coordinator': {
        'name': 'Neha Sharma',
        'coordinatorCode': 'CRD-1042',
        'city': 'Delhi',
        'mobile': '9876543210',
      },
      'proposal': {
        'proposalCity': 'Pune',
        'proposalLocation': 'Maharashtra',
        'proposalType': 'Consultation',
        'proposalStatus': 'under_review',
      },
      'timeline': [
        {'key': 'registered', 'state': 'done'},
        {'key': 'conference_call', 'state': 'current', 'dueInDays': 3},
        {'key': 'agreement', 'state': 'upcoming'},
      ],
    });

    expect(dashboard.clientName, 'Asha Foods');
    expect(dashboard.clientCity, 'Jaipur');
    expect(dashboard.coordinatorName, 'Neha Sharma');
    expect(dashboard.coordinatorCode, 'CRD-1042');
    expect(dashboard.coordinatorMobile, '9876543210');
    expect(dashboard.proposalCity, 'Pune');
    expect(dashboard.proposalLocation, 'Maharashtra');
    expect(dashboard.proposalType, 'Consultation');
    expect(dashboard.proposalStatus, 'under_review');
    expect(dashboard.timeline[1].dueInDays, 3);
    expect(dashboard.timeline[2].state, 'upcoming');
  });

  test('rejects dashboard responses missing required client fields', () {
    expect(
      () => ClientDashboardData.fromJson({
        'client': {'city': 'Jaipur'},
        'coordinator': {},
        'proposal': {},
        'timeline': [],
      }),
      throwsFormatException,
    );
  });
}
