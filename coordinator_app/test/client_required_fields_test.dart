import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/core/utils/validators.dart';

void main() {
  test('client phone is required and accepts supported phone formats', () {
    expect(Validators.requiredMobile(''), isNotNull);
    expect(Validators.requiredMobile('9876543210'), isNull);
    expect(Validators.requiredMobile('+91 98765 43210'), isNull);
  });

  test('client email is required and must be valid', () {
    expect(Validators.email(''), isNotNull);
    expect(Validators.email('invalid-email'), isNotNull);
    expect(Validators.email('client@example.com'), isNull);
  });
}
