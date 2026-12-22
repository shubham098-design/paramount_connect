import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/modules/client_form/controllers/client_form_controller.dart';

void main() {
  test('selecting another gender replaces the previous selection', () {
    final controller = ClientFormController();
    addTearDown(controller.onClose);

    controller.selectGender('Male');
    expect(controller.gender.toList(), ['Male']);

    controller.selectGender('Female');
    expect(controller.gender.toList(), ['Female']);

    controller.selectGender('Female');
    expect(controller.gender, isEmpty);
  });
}
