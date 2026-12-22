import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/data/models/client_model.dart';

void main() {
  test('maps Mongo client fields into the app model', () {
    final client = ClientModel.fromJson({
      '_id': '65ab12345678901234567890',
      'name': 'Sharma Enterprises',
      'city': 'Gurugram',
      'proposalCity': 'Manesar',
      'proposalLocation': 'Haryana',
      'proposalType': 'Consultation',
      'gender': ['male', 'female'],
      'contactPrivacy': true,
      'proposalStatus': 'under_review',
      'agreementStatus': 'signed',
      'callStatus': 'scheduled',
      'callDueAt': '2026-12-10T00:00:00.000Z',
    });

    expect(client.id, '65ab12345678901234567890');
    expect(client.gender, ['male', 'female']);
    expect(client.proposalCity, 'Manesar');
    expect(client.proposalType, 'Consultation');
    expect(client.status, 'Under Review');
    expect(client.agreementStatus, 'Signed');
    expect(client.callStatus, 'Scheduled');
    expect(client.callDueAt, DateTime.parse('2026-12-10T00:00:00.000Z'));
    expect(client.mobile, isNull);
  });

  test('creates an API payload using backend field names', () {
    final payload = ClientModel(
      name: 'Sharma Enterprises',
      city: 'Gurugram',
      proposalCity: 'Manesar',
      proposalLocation: 'Haryana',
      proposalType: 'Consultation',
      status: 'Under review',
      gender: const ['Male'],
      mobile: '+91 98765 43210',
      email: 'client@example.com',
      contactPrivacy: true,
    ).toApiJson();

    expect(payload, {
      'name': 'Sharma Enterprises',
      'city': 'Gurugram',
      'proposalCity': 'Manesar',
      'proposalLocation': 'Haryana',
      'proposalType': 'Consultation',
      'gender': ['male'],
      'contactPrivacy': true,
      'mobile': '+91 98765 43210',
      'email': 'client@example.com',
    });
  });
}
