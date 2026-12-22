import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/core/constants/indian_locations.dart';
import 'package:paramount_app/app/modules/client_app/client_registration/controllers/client_registration_controller.dart';

void main() {
  test(
    'client registration uses local Indian state and union territory options',
    () {
      final controller = ClientRegistrationController();
      addTearDown(controller.onClose);

      expect(controller.proposalLocations, hasLength(36));
      expect(
        controller.proposalLocations,
        containsAll([
          'Andhra Pradesh',
          'Uttar Pradesh',
          'Andaman and Nicobar Islands',
          'Jammu and Kashmir',
          'Ladakh',
          'Puducherry',
        ]),
      );
      expect(
        controller.proposalLocation.value,
        IndianLocations.proposalLocations.first,
      );
    },
  );
}
