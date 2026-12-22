import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/data/models/coordinator_model.dart';

void main() {
  test('maps coordinator dashboard profile fields', () {
    final coordinator = CoordinatorModel.fromJson({
      'name': 'Shubham',
      'city': 'New Delhi',
      'coordinatorCode': 'CRD-0042',
    });

    expect(coordinator.name, 'Shubham');
    expect(coordinator.city, 'New Delhi');
    expect(coordinator.id, 'CRD-0042');
  });

  test('maps coordinator ID card response fields', () {
    final coordinator = CoordinatorModel.fromJson({
      'name': 'Shubham',
      'coordinatorCode': 'CRD-0042',
      'city': 'New Delhi',
      'bloodGroup': 'B+',
      'operatingStates': ['Delhi', 'Haryana'],
      'homeBase': 'Muzaffarnagar',
      'mobile': '9876543210',
      'email': 'shubham@example.com',
      'referralCodeUsed': 'PESI-MUZ-7490',
      'status': 'active',
      'fatherName': 'Rajesh Kumar',
      'dateOfBirth': '1990-05-04T00:00:00.000Z',
      'gender': 'Male',
      'maritalStatus': 'Married',
      'emergencyContactNumber': '9876543211',
      'permanentAddress': 'House 1, Muzaffarnagar',
      'communicationAddress': 'House 2, Muzaffarnagar',
      'hasProfilePhoto': true,
    });

    expect(coordinator.name, 'Shubham');
    expect(coordinator.id, 'CRD-0042');
    expect(coordinator.city, 'New Delhi');
    expect(coordinator.approvedStates, ['Delhi', 'Haryana']);
    expect(coordinator.referralCode, 'PESI-MUZ-7490');
    expect(coordinator.status, 'Active');
    expect(coordinator.fatherName, 'Rajesh Kumar');
    expect(coordinator.dateOfBirth, '1990-05-04');
    expect(coordinator.gender, 'Male');
    expect(coordinator.maritalStatus, 'Married');
    expect(coordinator.emergencyContactNumber, '9876543211');
    expect(coordinator.permanentAddress, 'House 1, Muzaffarnagar');
    expect(coordinator.communicationAddress, 'House 2, Muzaffarnagar');
    expect(coordinator.hasProfilePhoto, isTrue);
  });
}
