import 'package:material_ui/material_ui.dart';

import 'app_controller.dart';
import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = await AppController.create();
  runApp(ParcelWeatherApp(controller: controller));
}

class ParcelWeatherApp extends StatelessWidget {
  const ParcelWeatherApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final dark = controller.darkMode;
          return MaterialApp(
            title: 'ParcelWeather',
            debugShowCheckedModeBanner: false,
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            theme: _theme(Brightness.light),
            darkTheme: _theme(Brightness.dark),
            home: switch (controller.stage) {
              AppStage.loading => const _StartupScreen(),
              AppStage.login => LoginScreen(controller: controller),
              AppStage.welcome => WelcomeScreen(controller: controller),
              AppStage.permissions => PermissionScreen(controller: controller),
              AppStage.dashboard => DashboardScreen(controller: controller),
            },
          );
        },
      );

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFB7F36B),
      brightness: brightness,
      surface: dark ? const Color(0xFF121B1C) : const Color(0xFFFFFFFF),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF091112) : const Color(0xFFF0F3EF),
      dividerColor: dark ? const Color(0xFF293537) : const Color(0xFFDCE3DC),
      textTheme: ThemeData(brightness: brightness).textTheme.copyWith(
            headlineLarge: TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
              fontSize: 34,
              height: 1.08,
              color: dark ? const Color(0xFFE9F1E9) : const Color(0xFF172321),
            ),
            headlineMedium: TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
              fontSize: 25,
              height: 1.15,
              color: dark ? const Color(0xFFE9F1E9) : const Color(0xFF172321),
            ),
            titleLarge: TextStyle(
              fontWeight: FontWeight.w700,
              color: dark ? const Color(0xFFE9F1E9) : const Color(0xFF172321),
            ),
            bodyMedium: TextStyle(color: dark ? const Color(0xFFB3C0B9) : const Color(0xFF52625B)),
          ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF111A1B) : const Color(0xFFF7F9F6),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: dark ? const Color(0xFF304043) : const Color(0xFFD4DDD5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: dark ? const Color(0xFF304043) : const Color(0xFFD4DDD5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? const Color(0xFF263334) : const Color(0xFF1E3029),
      ),
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
}