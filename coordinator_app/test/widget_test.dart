import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:paramount_app/app/core/network/api_helper.dart';
import 'package:paramount_app/app/core/utils/helpers.dart';
import 'package:paramount_app/app/modules/client_app/client_home/views/client_home_view.dart';
import 'package:paramount_app/app/routes/app_routes.dart';
import 'package:paramount_app/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('PESI app starts at role selection', (WidgetTester tester) async {
    await tester.pumpWidget(const app.PesiApp());
    await tester.pumpAndSettle();

    expect(find.text('How do you want to continue?'), findsOneWidget);
  });

  test('pending registration takes priority over role selection', () {
    expect(
      app.initialRouteForRole(null, hasPendingRegistration: true),
      AppRoutes.referralVerify,
    );
    expect(
      app.initialRouteForRole(null, hasRegistrationDraft: true),
      AppRoutes.registration,
    );
  });

  testWidgets('opens client home when a saved client session is restored', (
    WidgetTester tester,
  ) async {
    await ApiHelper.saveTokens({
      'accessToken': _validAccessToken(),
      'refreshToken': 'refresh-token',
      'user': {'role': 'client'},
    });

    await app.main();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ClientHomeView), findsOneWidget);
    expect(find.text('How do you want to continue?'), findsNothing);
  });

  testWidgets('long error feedback does not overflow its snackbar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const app.PesiApp());
    await tester.pumpAndSettle();

    AppFeedback.error(List.filled(500, 'share error details').join(' '));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    Get.closeAllSnackbars();
    await tester.pumpAndSettle();
  });
}

String _validAccessToken() {
  final expiry =
      DateTime.now().add(const Duration(minutes: 10)).millisecondsSinceEpoch ~/
      1000;
  final payload = base64Url
      .encode(utf8.encode(jsonEncode({'exp': expiry})))
      .replaceAll('=', '');
  return 'header.$payload.signature';
}
