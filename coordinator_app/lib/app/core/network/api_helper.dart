import 'dart:convert';
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_exception.dart';

class ApiHelper {
  static const _sessionKey = 'auth_session';
  static const liveLocationSharingRequestedKey =
      'coordinator_live_location_sharing_requested';
  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000/api/v1',
  );

  static String? _accessToken;
  static String? _refreshToken;
  static String? _userRole;
  static final _sessionInvalidatedController =
      StreamController<String?>.broadcast();
  static Future<bool>? _refreshInProgress;
  static bool _sessionInvalidationNotified = false;

  static final Dio _dio =
      Dio(
          BaseOptions(
            baseUrl: _baseUrl.endsWith('/') ? _baseUrl : '$_baseUrl/',
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 30),
            sendTimeout: const Duration(seconds: 30),
            headers: const {'Content-Type': 'application/json'},
          ),
        )
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              final token = _accessToken;
              if (token != null && token.isNotEmpty) {
                options.headers['Authorization'] = 'Bearer $token';
              }
              handler.next(options);
            },
            onError: (error, handler) {
              final code = _responseCode(error);
              final authorization =
                  error.requestOptions.headers['Authorization'];
              if ((code == 'ACCOUNT_INACTIVE' || code == 'ACCOUNT_DELETED') &&
                  authorization is String &&
                  authorization.startsWith('Bearer ')) {
                _notifySessionInvalidated(_userRole);
              }
              handler.next(error);
            },
          ),
        );

  static String? get refreshToken => _refreshToken;
  static String? get accessToken => _accessToken;
  static String? get userRole => _userRole;
  static Stream<String?> get sessionInvalidations =>
      _sessionInvalidatedController.stream;
  static String get baseUrl => _baseUrl.endsWith('/') ? _baseUrl : '$_baseUrl/';

  @visibleForTesting
  static void setHttpClientAdapterForTesting(HttpClientAdapter adapter) {
    _dio.httpClientAdapter.close(force: true);
    _dio.httpClientAdapter = adapter;
  }

  static String urlFor(String path) {
    final baseUrl = _baseUrl.endsWith('/') ? _baseUrl : '$_baseUrl/';
    return Uri.parse(baseUrl).resolve(path).toString();
  }

  static Stream<String> streamGetSse(String path) async* {
    final response = await _dio.get<ResponseBody>(
      path,
      options: Options(responseType: ResponseType.stream),
    );
    final body = response.data;
    if (body == null) return;

    await for (final line
        in body.stream
            .cast<List<int>>()
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      if (line.startsWith('data:')) {
        final data = line.substring(5).trim();
        if (data.isNotEmpty) yield data;
      }
    }
  }

  static Future<String?> restoreSessionRole() async {
    _accessToken = null;
    _refreshToken = null;
    _userRole = null;

    final preferences = await SharedPreferences.getInstance();
    final savedSession = preferences.getString(_sessionKey);
    if (savedSession == null) return null;

    Map<String, dynamic> session;
    try {
      final decoded = jsonDecode(savedSession);
      if (decoded is! Map) {
        await clearTokens();
        return null;
      }
      session = Map<String, dynamic>.from(decoded);
    } on FormatException {
      await clearTokens();
      return null;
    }

    final accessToken = session['accessToken'];
    final refreshToken = session['refreshToken'];
    final role = session['role'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty ||
        role is! String ||
        role.isEmpty) {
      await clearTokens();
      return null;
    }

    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _userRole = role;
    if (role == 'client') {
      await preferences.remove(liveLocationSharingRequestedKey);
    }
    if (role == 'client' && session['mustChangePassword'] == true) {
      await clearTokens();
      return null;
    }
    if (_isAccessTokenExpired(accessToken)) await _refreshSession();
    return _userRole;
  }

  static Future<Map<String, dynamic>> post(
    String path, {
    required Map<String, dynamic> body,
    bool retryOnUnauthorized = false,
  }) async {
    try {
      final response = await _dio.post<Object?>(path, data: body);
      return _parseResponse(response.data);
    } on DioException catch (error) {
      if (retryOnUnauthorized &&
          _shouldRefreshSession(error) &&
          await _refreshSession()) {
        try {
          final response = await _dio.post<Object?>(path, data: body);
          return _parseResponse(response.data);
        } on DioException catch (retryError) {
          throw _toApiException(retryError);
        }
      }
      throw _toApiException(error);
    }
  }

  static Future<Map<String, dynamic>> postMultipart(
    String path, {
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    FormData buildFormData() {
      return FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: fileName,
          contentType: DioMediaType.parse(mimeType),
        ),
      });
    }

    try {
      final response = await _dio.post<Object?>(path, data: buildFormData());
      return _parseResponse(response.data);
    } on DioException catch (error) {
      if (_shouldRefreshSession(error) && await _refreshSession()) {
        try {
          final response = await _dio.post<Object?>(
            path,
            data: buildFormData(),
          );
          return _parseResponse(response.data);
        } on DioException catch (retryError) {
          throw _toApiException(retryError);
        }
      }
      throw _toApiException(error);
    }
  }

  static Future<Map<String, dynamic>> patch(
    String path, {
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _dio.patch<Object?>(path, data: body);
      return _parseResponse(response.data);
    } on DioException catch (error) {
      if (_shouldRefreshSession(error) && await _refreshSession()) {
        try {
          final response = await _dio.patch<Object?>(path, data: body);
          return _parseResponse(response.data);
        } on DioException catch (retryError) {
          throw _toApiException(retryError);
        }
      }
      throw _toApiException(error);
    }
  }

  static Future<Map<String, dynamic>> get(String path) async {
    try {
      final response = await _dio.get<Object?>(path);
      return _parseResponse(response.data);
    } on DioException catch (error) {
      if (_shouldRefreshSession(error) && await _refreshSession()) {
        try {
          final response = await _dio.get<Object?>(path);
          return _parseResponse(response.data);
        } on DioException catch (retryError) {
          throw _toApiException(retryError);
        }
      }
      throw _toApiException(error);
    }
  }

  static Future<void> delete(String path) async {
    try {
      final response = await _dio.delete<Object?>(path);
      _parseResponse(response.data);
    } on DioException catch (error) {
      if (_shouldRefreshSession(error) && await _refreshSession()) {
        try {
          final response = await _dio.delete<Object?>(path);
          _parseResponse(response.data);
          return;
        } on DioException catch (retryError) {
          throw _toApiException(retryError);
        }
      }
      throw _toApiException(error);
    }
  }

  static Future<Uint8List> getBytes(String path) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const ApiException('The server returned an empty file');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (error) {
      if (_shouldRefreshSession(error) && await _refreshSession()) {
        try {
          final response = await _dio.get<List<int>>(
            path,
            options: Options(responseType: ResponseType.bytes),
          );
          final bytes = response.data;
          if (bytes == null || bytes.isEmpty) {
            throw const ApiException('The server returned an empty file');
          }
          return Uint8List.fromList(bytes);
        } on DioException catch (retryError) {
          throw _toApiException(retryError);
        }
      }
      throw _toApiException(error);
    }
  }

  static Future<bool> _refreshSession() async {
    final inProgress = _refreshInProgress;
    if (inProgress != null) return inProgress;
    final refresh = _performRefreshSession();
    _refreshInProgress = refresh;
    try {
      return await refresh;
    } finally {
      if (identical(_refreshInProgress, refresh)) {
        _refreshInProgress = null;
      }
    }
  }

  static Future<bool> _performRefreshSession() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    final savedSession = preferences.getString(_sessionKey);
    if (savedSession != null) {
      try {
        final decoded = jsonDecode(savedSession);
        if (decoded is Map) {
          final session = Map<String, dynamic>.from(decoded);
          final savedAccessToken = session['accessToken'];
          final savedRefreshToken = session['refreshToken'];
          final savedRole = session['role'];
          if (savedAccessToken is String &&
              savedRefreshToken is String &&
              savedRole is String) {
            _accessToken = savedAccessToken;
            _refreshToken = savedRefreshToken;
            _userRole = savedRole;
          }
        }
      } on FormatException {
        await clearTokens();
        return false;
      }
    }

    final refreshToken = _refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) return false;

    try {
      final response = await _dio.post<Object?>(
        'auth/refresh',
        data: {'refreshToken': refreshToken},
        options: Options(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
          sendTimeout: const Duration(seconds: 5),
        ),
      );
      await saveTokens(_parseResponse(response.data));
      return true;
    } on DioException catch (error) {
      final responseData = error.response?.data;
      final code = responseData is Map ? responseData['code'] : null;
      if (error.response?.statusCode == 401 ||
          code == 'INVALID_REFRESH_TOKEN') {
        final role = _userRole;
        await clearTokens();
        _notifySessionInvalidated(role);
        return false;
      }
      debugPrint('Could not refresh saved session: ${error.message}');
      return false;
    } on ApiException catch (error) {
      if (error.code == 'INVALID_REFRESH_TOKEN') {
        final role = _userRole;
        await clearTokens();
        _notifySessionInvalidated(role);
        return false;
      }
      debugPrint('Could not refresh saved session: ${error.message}');
      return false;
    }
  }

  static bool _shouldRefreshSession(DioException error) {
    if (error.response?.statusCode != 401) return false;
    final code = _responseCode(error);
    return code != 'ACCOUNT_DELETED' && code != 'ACCOUNT_INACTIVE';
  }

  static String? _responseCode(DioException error) {
    final data = error.response?.data;
    return data is Map && data['code'] is String
        ? data['code'] as String
        : null;
  }

  static ApiException _toApiException(DioException error) {
    final response = error.response;
    if (response != null) {
      return ApiException.fromResponseData(
        response.data,
        statusCode: response.statusCode,
      );
    }

    return ApiException(
      error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout ||
              error.type == DioExceptionType.sendTimeout
          ? 'The connection timed out. Check your internet and try again.'
          : error.type == DioExceptionType.cancel
          ? 'The request was cancelled. Please try again.'
          : 'Could not connect to the service. Check your internet and try again.',
    );
  }

  static Map<String, dynamic> _parseResponse(Object? responseData) {
    if (responseData is! Map) {
      throw const ApiException('The server returned an invalid response');
    }
    if (responseData['success'] != true) {
      throw ApiException.fromResponseData(responseData);
    }
    final data = responseData['data'];
    if (data == null) return <String, dynamic>{};
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const ApiException('The server returned an invalid response');
  }

  static Future<void> saveTokens(Map<String, dynamic> data) async {
    final accessToken = data['accessToken'];
    final refreshToken = data['refreshToken'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty) {
      throw const ApiException(
        'The server did not return valid session tokens',
      );
    }

    final user = data['user'];
    final userRole = user is Map ? user['role'] : null;
    final coordinator = data['coordinator'];
    final role = userRole is String
        ? userRole
        : coordinator is Map
        ? 'coordinator'
        : null;
    if (role == null || role.isEmpty) {
      throw const ApiException('The server did not return a valid user role');
    }

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _sessionKey,
      jsonEncode({
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'role': role,
        'mustChangePassword': data['mustChangePassword'] == true,
      }),
    );
    if (!saved) {
      throw const ApiException('Could not save your session on this device');
    }
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _userRole = role;
    _sessionInvalidationNotified = false;
    if (role == 'client') {
      await preferences.remove(liveLocationSharingRequestedKey);
    }
  }

  static Future<void> clearTokens() async {
    _accessToken = null;
    _refreshToken = null;
    _userRole = null;
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_sessionKey);
    await preferences.remove(liveLocationSharingRequestedKey);
  }

  static void _notifySessionInvalidated(String? role) {
    if (_sessionInvalidationNotified) return;
    _sessionInvalidationNotified = true;
    _sessionInvalidatedController.add(role);
  }

  static bool _isAccessTokenExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map || payload['exp'] is! num) return true;
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(
        (payload['exp'] as num).toInt() * 1000,
      );
      return !expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 1)));
    } on FormatException {
      return true;
    }
  }
}
