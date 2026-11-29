
import 'dart:convert';

import 'package:flutter/material.dart';

import 'screens/welcome_screen.dart';
import 'screens/alarm_ringing_screen.dart';
import 'services/notification_service.dart';

final GlobalKey<NavigatorState> navKey =
GlobalKey<NavigatorState>();

class AppColors {
  static const Color background = Color(0xFF10090C);
  static const Color surface = Color(0xFF251217);
  static const Color primary = Color(0xFF921C2C);
  static const Color secondary = Color(0xFFC5A16C);
  static const Color textWhite = Color(0xFFF7F7F7);
  static const Color textMuted = Color(0xFFC5A16C);
}

String? _pendingAlarmPayload;
bool _ringingScreenOpened = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await NotificationService.instance.init(
    onTap: (response) {
      final payload = response.payload;

      if (payload != null && payload.isNotEmpty) {
        _openRingingScreen(payload);
      }
    },
  );

  final launchDetails =
  await NotificationService.instance.getLaunchDetails();

  final launchPayload =
      launchDetails?.notificationResponse?.payload;

  if (launchDetails?.didNotificationLaunchApp == true &&
      launchPayload != null &&
      launchPayload.isNotEmpty) {
    _pendingAlarmPayload = launchPayload;
  }

  runApp(const MyApp());
}

void _openRingingScreen(String payload) {
  final navigator = navKey.currentState;

  if (navigator == null) {
    _pendingAlarmPayload = payload;
    return;
  }

  if (_ringingScreenOpened) return;

  try {
    final decoded = jsonDecode(payload);

    if (decoded is! Map<String, dynamic>) {
      debugPrint('Invalid alarm notification payload.');
      return;
    }

    final data = decoded;

    final rawId = data['id'];

    final int? alarmId = rawId is int
        ? rawId
        : int.tryParse(rawId?.toString() ?? '');

    if (alarmId == null) {
      debugPrint('Invalid alarm ID in notification payload.');
      return;
    }

    _ringingScreenOpened = true;

    navigator
        .push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => AlarmRingingScreen(
          alarmId: alarmId,
          domain: data['domain'] as String? ?? 'Islamic',
          soundId:
          data['soundId'] as String? ?? 'gentle_chimes',
          customSoundPath:
          data['customSoundPath'] as String?,
          label: data['label'] as String? ?? '',
        ),
      ),
    )
        .then((_) {
      _ringingScreenOpened = false;
    });
  } catch (e) {
    _ringingScreenOpened = false;
    debugPrint('Alarm screen error: $e');
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final payload = _pendingAlarmPayload;
      _pendingAlarmPayload = null;

      if (payload != null) {
        _openRingingScreen(payload);
      }
    });
  }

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
          iconTheme: IconThemeData(
            color: AppColors.textWhite,
          ),
          titleTextStyle: TextStyle(
            color: AppColors.textWhite,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(
            color: AppColors.textWhite,
          ),
          bodyMedium: TextStyle(
            color: AppColors.textWhite,
          ),
          titleLarge: TextStyle(
            color: AppColors.textWhite,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      home: const WelcomeScreen(),
    );
  }
}
