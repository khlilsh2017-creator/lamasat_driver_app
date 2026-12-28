import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'services/driver_controller.dart';
import 'services/fcm_service.dart';
import 'services/notification_service.dart';
import 'services/offline_cache_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();

  final apiClient = ApiClient();
  final cache = OfflineCacheService();
  final controller = DriverController(apiClient: apiClient, cache: cache);

  await FcmService.init(
    onForegroundMessage: (msg) {
      controller.handleIncomingPushMessage(
        title: msg.notification?.title ?? msg.data['title']?.toString(),
        body: msg.notification?.body ?? msg.data['body']?.toString(),
      );
    },
    onMessageOpenedApp: (_) {
      controller.refreshOrders(silent: true);
    },
    onTokenRefresh: (_) {
      controller.registerFcmToken();
    },
  );

  runApp(LamasatDriverApp(controller: controller));
  controller.bootstrap();
}

class LamasatDriverApp extends StatelessWidget {
  final DriverController controller;

  const LamasatDriverApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final display = controller.displaySettings;
        return MaterialApp(
          title: 'مندوبي - لمسات منزلية',
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar', 'YE'),
          supportedLocales: const [
            Locale('ar', 'YE'),
            Locale('ar'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.light(seedColor: display.accentColor),
          darkTheme: AppTheme.dark(seedColor: display.accentColor),
          themeMode: controller.themeMode,
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(display.fontScale),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: controller.isBootstrapping
              ? const _SplashScreen()
              : controller.isLoggedIn
                  ? HomeShell(controller: controller)
                  : LoginScreen(controller: controller),
        );
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_shipping_rounded, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'مندوبي - لمسات منزلية',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
