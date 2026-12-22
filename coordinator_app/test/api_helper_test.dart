import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/core/network/api_exception.dart';
import 'package:paramount_app/app/core/network/api_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await ApiHelper.clearTokens();
    ApiHelper.setHttpClientAdapterForTesting(IOHttpClientAdapter());
  });

  test('persists and restores coordinator login session', () async {
    await ApiHelper.saveTokens({
      'accessToken': _validAccessToken(),
      'refreshToken': 'refresh-token',
      'user': {'role': 'coordinator'},
    });

    expect(await ApiHelper.restoreSessionRole(), 'coordinator');
  });

  test('preserves pending location sharing for coordinator login', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(ApiHelper.liveLocationSharingRequestedKey, true);

    await ApiHelper.saveTokens({
      'accessToken': _validAccessToken(),
      'refreshToken': 'refresh-token',
      'user': {'role': 'coordinator'},
    });

    expect(
      preferences.getBool(ApiHelper.liveLocationSharingRequestedKey),
      isTrue,
    );
  });

  test('persists signup session as coordinator', () async {
    await ApiHelper.saveTokens({
      'accessToken': _validAccessToken(),
      'refreshToken': 'refresh-token',
      'coordinator': {'status': 'active'},
    });

    expect(await ApiHelper.restoreSessionRole(), 'coordinator');
  });

  test('persists and restores a client login session', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(ApiHelper.liveLocationSharingRequestedKey, true);

    await ApiHelper.saveTokens({
      'accessToken': _validAccessToken(),
      'refreshToken': 'refresh-token',
      'user': {'role': 'client'},
    });

    expect(await ApiHelper.restoreSessionRole(), 'client');
    expect(
      preferences.getBool(ApiHelper.liveLocationSharingRequestedKey),
      isNull,
    );
  });

  test(
    'does not restore a client session requiring a password change',
    () async {
      await ApiHelper.saveTokens({
        'accessToken': _validAccessToken(),
        'refreshToken': 'refresh-token',
        'user': {'role': 'client'},
        'mustChangePassword': true,
      });

      expect(await ApiHelper.restoreSessionRole(), isNull);
    },
  );

  test('maps backend validation errors to readable field messages', () {
    final error = ApiException.fromResponseData({
      'success': false,
      'code': 'VALIDATION_ERROR',
      'message': 'Please check the information you entered.',
      'errors': [
        {'field': 'mobile', 'message': 'Mobile number is required.'},
        {'field': 'email', 'message': 'Enter a valid email address.'},
      ],
    });

    expect(
      error.message,
      'Mobile number is required. Enter a valid email address.',
    );
  });

  test('decodes JSON errors returned as bytes', () {
    final error = ApiException.fromResponseData(
      utf8.encode(
        jsonEncode({
          'success': false,
          'code': 'STORAGE_NOT_CONFIGURED',
          'message': 'Storage is unavailable',
        }),
      ),
      statusCode: 503,
    );

    expect(
      error.message,
      'Document uploads are temporarily unavailable. Please contact support.',
    );
    expect(error.statusCode, 503);
  });

  test('does not expose technical details from server errors', () {
    final error = ApiException.fromResponseData({
      'success': false,
      'message': 'MongoServerSelectionError: internal-host:27017',
    }, statusCode: 500);

    expect(
      error.message,
      'Something went wrong on our end. Please try again later.',
    );
  });

  test('invalidated refresh session emits one account logout event', () async {
    final adapter = _RevokedSessionAdapter();
    ApiHelper.setHttpClientAdapterForTesting(adapter);
    await ApiHelper.saveTokens({
      'accessToken': _validAccessToken(),
      'refreshToken': 'refresh-token',
      'user': {'role': 'coordinator'},
    });
    final invalidation = ApiHelper.sessionInvalidations.first;

    await Future.wait([
      expectLater(
        ApiHelper.get('coordinator/profile'),
        throwsA(isA<ApiException>()),
      ),
      expectLater(
        ApiHelper.get('coordinator/clients'),
        throwsA(isA<ApiException>()),
      ),
    ]);

    expect(await invalidation, 'coordinator');
    expect(adapter.refreshRequests, 1);
    expect(ApiHelper.accessToken, isNull);
  });

  test(
    'inactive account response invalidates session without a refresh',
    () async {
      final adapter = _RevokedSessionAdapter(
        accountCode: 'ACCOUNT_INACTIVE',
        accountStatus: 403,
      );
      ApiHelper.setHttpClientAdapterForTesting(adapter);
      await ApiHelper.saveTokens({
        'accessToken': _validAccessToken(),
        'refreshToken': 'refresh-token',
        'user': {'role': 'client'},
      });
      final invalidation = ApiHelper.sessionInvalidations.first;

      await expectLater(
        ApiHelper.get('client/home'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            'ACCOUNT_INACTIVE',
          ),
        ),
      );

      expect(await invalidation, 'client');
      expect(adapter.refreshRequests, 0);
    },
  );
}

class _RevokedSessionAdapter implements HttpClientAdapter {
  final String accountCode;
  final int accountStatus;
  int refreshRequests = 0;

  _RevokedSessionAdapter({
    this.accountCode = 'UNAUTHORIZED',
    this.accountStatus = 401,
  });

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final isRefreshRequest = options.path.endsWith('auth/refresh');
    if (isRefreshRequest) refreshRequests++;
    return ResponseBody.fromString(
      jsonEncode({
        'success': false,
        'code': isRefreshRequest ? 'INVALID_REFRESH_TOKEN' : accountCode,
        'message': 'Account unavailable',
      }),
      isRefreshRequest ? 401 : accountStatus,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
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
