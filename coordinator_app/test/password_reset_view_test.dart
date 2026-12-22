import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/modules/auth/password_reset/controllers/password_reset_controller.dart';
import 'package:paramount_app/app/modules/auth/password_reset/views/password_reset_view.dart';

void main() {
  tearDown(Get.reset);

  testWidgets('shows OTP and new-password inputs after requesting a code', (
    tester,
  ) async {
    final controller = PasswordResetController(role: 'coordinator');
    Get.put(controller);

    await tester.pumpWidget(const GetMaterialApp(home: PasswordResetView()));
    await tester.pumpAndSettle();

    expect(find.text('Reset your coordinator password'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);

    controller.otpSent.value = true;
    await tester.pumpAndSettle();

    expect(find.text('Email verification code'), findsOneWidget);
    expect(find.text('New password'), findsOneWidget);
    expect(find.text('Confirm new password'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(3));
  });
}
