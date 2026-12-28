import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'api_client.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

class FcmService {
  static bool _initialized = false;
  static String? _currentToken;

  static String? get currentToken => _currentToken;
  static bool get isInitialized => _initialized;

  static Future<void> init({
    void Function(RemoteMessage message)? onForegroundMessage,
    void Function(RemoteMessage message)? onMessageOpenedApp,
    void Function(String token)? onTokenRefresh,
  }) async {
    if (_initialized) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _currentToken = await messaging.getToken();

      FirebaseMessaging.onMessage.listen((msg) {
        if (onForegroundMessage != null) {
          onForegroundMessage(msg);
        }
      });

      FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        if (onMessageOpenedApp != null) {
          onMessageOpenedApp(msg);
        }
      });

      messaging.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        if (onTokenRefresh != null) {
          onTokenRefresh(newToken);
        }
      });

      _initialized = true;
    } catch (_) {
      // Graceful fallback on devices without Google Play Services
    }
  }

  static Future<bool> registerTokenWithServer({
    required ApiClient apiClient,
    required int driverId,
  }) async {
    if (!_initialized) return false;
    try {
      final token = _currentToken ?? await FirebaseMessaging.instance.getToken();
      if (token == null || token.trim().isEmpty) return false;
      _currentToken = token;

      await apiClient.post('/api/register-fcm-token', {
        'token': token,
        'driver_id': driverId,
        'device_info': 'Lamasat Driver Android (Flutter v2.5)',
      });
      return true;
    } catch (_) {
      return false;
    }
  }
}
