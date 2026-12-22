import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'dart:async';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/services/coordinator_device_data_service.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../routes/app_routes.dart';
import '../models/client_dashboard_data.dart';

class ClientHomeController extends GetxController {
  static const _liveLocationChannel = MethodChannel('pesi/live_location');
  final dashboard = Rxn<ClientDashboardData>();
  final profilePhotoBytes = Rxn<Uint8List>();
  final isLoading = false.obs;
  final errorMessage = ''.obs;
  final isLoggingOut = false.obs;
  Timer? _liveLocationTimer;
  StreamSubscription<Position>? _liveLocationSubscription;
  bool _hasSessionAccess = true;
  bool _hasLoggedLocationError = false;

  @override
  void onInit() {
    super.onInit();
    loadDashboard();
    startLiveLocation();
  }

  Future<void> startLiveLocation({bool startSession = true}) async {
    if (!_hasSessionAccess) return;
    _liveLocationTimer?.cancel();
    final permission =
        await CoordinatorDeviceDataService.requestLocationPermission();
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return;
    }
    try {
      final position = await CoordinatorDeviceDataService.getCurrentLocation(
        requestPermission: false,
      );
      if (startSession) {
        await ApiHelper.post(
          'client/live-location/start',
          body: {
            'consent': true,
            'location': {
              'latitude': position.latitude,
              'longitude': position.longitude,
            },
          },
        );
      }
      if (!_hasSessionAccess) return;
      if (Platform.isAndroid) {
        await _liveLocationChannel.invokeMethod<void>('start', {
          'baseUrl': ApiHelper.baseUrl,
          'role': 'client',
        });
      } else if (Platform.isIOS) {
        await _liveLocationSubscription?.cancel();
        _liveLocationSubscription =
            Geolocator.getPositionStream(
              locationSettings: AppleSettings(
                accuracy: LocationAccuracy.high,
                pauseLocationUpdatesAutomatically: false,
                allowBackgroundLocationUpdates: true,
                showBackgroundLocationIndicator: true,
                distanceFilter: 0,
              ),
            ).listen((_) async {
              if (!_hasSessionAccess) return;
              try {
                final position =
                    await CoordinatorDeviceDataService.getCurrentLocation(
                      requestPermission: false,
                    );
                await ApiHelper.post(
                  'client/live-location/update',
                  body: {
                    'latitude': position.latitude,
                    'longitude': position.longitude,
                  },
                );
                _hasLoggedLocationError = false;
              } on Exception catch (error, stackTrace) {
                if (!_hasLoggedLocationError) {
                  debugPrint(
                    'Client live location update failed: $error\n$stackTrace',
                  );
                  _hasLoggedLocationError = true;
                }
              }
            });
      } else {
        _liveLocationTimer?.cancel();
        _liveLocationTimer = Timer.periodic(const Duration(seconds: 30), (
          _,
        ) async {
          if (!_hasSessionAccess) return;
          try {
            final position =
                await CoordinatorDeviceDataService.getCurrentLocation(
                  requestPermission: false,
                );
            await ApiHelper.post(
              'client/live-location/update',
              body: {
                'latitude': position.latitude,
                'longitude': position.longitude,
              },
            );
            _hasLoggedLocationError = false;
          } on Exception catch (error, stackTrace) {
            if (!_hasLoggedLocationError) {
              debugPrint(
                'Client live location update failed: $error\n$stackTrace',
              );
              _hasLoggedLocationError = true;
            }
          }
        });
      }
    } on ApiException {
      // Live sharing remains opt-out and dashboard loading is unaffected.
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not start client live location: $error\n$stackTrace');
    }
  }

  Future<void> stopLiveLocation() async {
    if (Platform.isAndroid) {
      await _liveLocationChannel.invokeMethod<void>('stop');
    } else {
      _liveLocationTimer?.cancel();
      _liveLocationTimer = null;
      await _liveLocationSubscription?.cancel();
      _liveLocationSubscription = null;
    }
  }

  Future<void> handleSessionAccessRevoked() async {
    _hasSessionAccess = false;
    _liveLocationTimer?.cancel();
    _liveLocationTimer = null;
    await _liveLocationSubscription?.cancel();
    _liveLocationSubscription = null;
  }

  @override
  void onClose() {
    _liveLocationTimer?.cancel();
    unawaited(_liveLocationSubscription?.cancel());
    super.onClose();
  }

  Future<void> loadDashboard() async {
    if (isLoading.value) return;
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final response = await ApiHelper.get('client/home');
      final loadedDashboard = ClientDashboardData.fromJson(response);
      dashboard.value = loadedDashboard;
      try {
        profilePhotoBytes.value = await ApiHelper.getBytes(
          'client/profile/photo',
        );
      } on ApiException {
        profilePhotoBytes.value = null;
      }
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } on FormatException {
      errorMessage.value = 'The server returned invalid dashboard data';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> signOut() async {
    if (isLoggingOut.value) return;
    isLoggingOut.value = true;
    try {
      String? logoutError;
      final refreshToken = ApiHelper.refreshToken;
      if (refreshToken != null && refreshToken.isNotEmpty) {
        try {
          await ApiHelper.post(
            'auth/logout',
            body: {'refreshToken': refreshToken},
          );
        } on ApiException catch (error) {
          logoutError = error.message;
        }
      }

      await ApiHelper.clearTokens();
      Get.offAllNamed(AppRoutes.roleSelect);
      if (logoutError == null) {
        AppFeedback.success('Logged out successfully');
      } else {
        AppFeedback.error(
          'Logged out on this device, but the server session could not be revoked: $logoutError',
        );
      }
    } finally {
      isLoggingOut.value = false;
    }
  }
}
