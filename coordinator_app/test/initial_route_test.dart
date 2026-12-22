import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/routes/app_routes.dart';
import 'package:paramount_app/main.dart';

void main() {
  test('resumes pending registration at referral verification', () {
    expect(
      initialRouteForRole(null, hasPendingRegistration: true),
      AppRoutes.referralVerify,
    );
  });

  test('requires startup permissions before any role can proceed', () {
    expect(shouldShowStartupPermissions(), isTrue);
  });
}
