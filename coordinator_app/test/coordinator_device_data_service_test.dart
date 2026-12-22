import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/core/services/coordinator_device_data_service.dart';

void main() {
  test('registration contacts omit phone numbers outside API length limits', () {
    final contacts = CoordinatorDeviceDataService.contactsForRegistration([
      const Contact(
        displayName: '  Valid Contact  ',
        phones: [
          Phone(number: '12'),
          Phone(number: '+91 98765 43210'),
          Phone(number: '1234567890123456789012345'),
        ],
      ),
    ]);

    expect(contacts, [
      {'name': 'Valid Contact', 'phone': '+91 98765 43210'},
    ]);
  });
}
