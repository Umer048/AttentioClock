import 'dart:convert';
import 'package:flutter/material.dart';
import 'screens/welcome_screen.dart';
import 'screens/alarm_ringing_screen.dart';
import 'services/notification_service.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

// ATTENTIOCLOCK — RUBY NOIR / CHAMPAGNE
class AppColors {
  static const Color background = Color(0xFF10090C); // Warm near-black
  static const Color surface = Color(0xFF251217);    // Deep wine cards
  static const Color maroon = Color(0xFF9E1B32);     // Rich ruby primary
  static const Color maroonLight = Color(0xFFC13B50); // Ruby highlight
  static const Color gold = Color(0xFFF7E9DC);       // Champagne ivory: primary text
  static const Color goldLight = Color(0xFFDCC8BE);  // Muted warm secondary text
  static const Color textDark = Color(0xFFF7E9DC);   // High-contrast text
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
        scaffoldBackgroundColor: AppColors.background, // Dark background
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.maroon,
          primary: AppColors.maroon,
          secondary: AppColors.gold,
          surface: AppColors.surface,
          brightness: Brightness.dark,
        ),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: AppColors.gold),
          titleTextStyle: TextStyle(color: AppColors.gold, fontSize: 22, fontWeight: FontWeight.bold),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.maroon, // Ruby primary button
            foregroundColor: AppColors.gold, // Clear champagne text on ruby
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1),
            elevation: 4,
          ),
        ),
        // High-contrast warm ivory text for readability
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: AppColors.gold),
          bodyMedium: TextStyle(color: AppColors.goldLight),
          titleLarge: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold),
        ),
      ),
      home: const WelcomeScreen(),
    );
  }
}