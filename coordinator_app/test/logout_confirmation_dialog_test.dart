import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/core/widgets/logout_confirmation_dialog.dart';

void main() {
  testWidgets('logout dialog shows progress and blocks repeat taps', (
    tester,
  ) async {
    final isLoggingOut = false.obs;
    final logoutCompleter = Completer<void>();
    var logoutCalls = 0;

    await tester.pumpWidget(
      GetMaterialApp(
        home: LogoutConfirmationDialog(
          message: 'Confirm logout',
          isLoggingOut: isLoggingOut,
          onLogout: () async {
            logoutCalls += 1;
            isLoggingOut.value = true;
            await logoutCompleter.future;
            isLoggingOut.value = false;
          },
        ),
      ),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pump();

    expect(find.text('Logging out...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .onPressed,
      isNull,
    );

    logoutCompleter.complete();
    await tester.pumpAndSettle();
    expect(logoutCalls, 1);
    expect(find.text('Log out'), findsOneWidget);
  });
}
