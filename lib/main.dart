import 'dart:convert';
import 'package:flutter/material.dart';
import 'screens/welcome_screen.dart';
import 'screens/alarm_ringing_screen.dart';
import 'services/notification_service.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

// RUBY NOIR COLORS
class AppColors {
  static const Color background = Color(0xFF10090C); // Glossy Black (Darkest)
  static const Color surface = Color(0xFF251217); // Dark Wine (Cards)
  static const Color primary = Color(0xFF921C2C); // Deep Ruby
  static const Color secondary = Color(0xFFC5A16C); // Champagne Gold
  static const Color accent = Color(0xFFF4DEDE); // Soft Blush Pink
  static const Color textWhite = Color(0xFFF7F7F7); // Crisp White
  static const Color textMuted = Color(0xFFC5A16C); // Champagne Gold for secondary text
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await NotificationService.instance.init(onTap: (response) {
    if (response.payload != null) {
      final data = jsonDecode(response.payload!);
      navKey.currentState?.push(MaterialPageRoute(
        builder: (_) => AlarmRingingScreen(
          alarmId: data['id'],
          domain: data['domain'],
          soundId: data['soundId'],
          customSoundPath: data['customSoundPath'],
          label: data['label'],
        ),
      ));
    }
  });

  // Ask for permissions as soon as the app opens
  await NotificationService.instance.requestPermissions();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navKey,
      debugShowCheckedModeBanner: false,
      title: 'AttentioClock',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          surface: AppColors.surface,
          onPrimary: Colors.white,
          onSecondary: AppColors.background,
          onSurface: AppColors.textWhite,
        ),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: AppColors.textWhite),
          titleTextStyle: TextStyle(
              color: AppColors.textWhite,
              fontSize: 22,
              fontWeight: FontWeight.bold),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary, // Deep Ruby Button
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1),
          ),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: AppColors.textWhite),
          bodyMedium: TextStyle(color: AppColors.textWhite),
          titleLarge: TextStyle(
              color: AppColors.textWhite, fontWeight: FontWeight.bold),
        ),
      ),
      home: const WelcomeScreen(),
    );
  }
}