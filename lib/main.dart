
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/welcome_screen.dart';
import 'screens/home_screen.dart';
import 'screens/alarm_ringing_screen.dart';
import 'services/notification_service.dart';
import 'services/alarm_storage_service.dart';

final GlobalKey<NavigatorState> navKey =
GlobalKey<NavigatorState>();

const MethodChannel _alarmChannel =
MethodChannel('com.muqaddas.attentio_clock/alarm');

class AppColors {
  static const Color background = Color(0xFF10090C);
  static const Color surface = Color(0xFF251217);
  static const Color primary = Color(0xFF921C2C);
  static const Color secondary = Color(0xFFC5A16C);
  static const Color textWhite = Color(0xFFF7F7F7);
  static const Color textMuted = Color(0xFFC5A16C);
}

String? _pendingAlarmPayload;
Map<String, dynamic>? _pendingNativeAlarmData;

bool _ringingScreenOpened = false;
bool _openingAlarm = false;
String? _activeNativeOccurrenceKey;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  bool showWelcome = true;

  try {
    final prefs = await SharedPreferences.getInstance();
    showWelcome =
    !(prefs.getBool('attentio_welcome_completed') ?? false);
  } catch (e) {
    debugPrint('Could not read welcome status: $e');
  }

  runApp(MyApp(showWelcome: showWelcome));

  unawaited(_initializeNativeAlarmBridge());
  unawaited(_initializeNotifications());
}

Future<void> _initializeNativeAlarmBridge() async {
  try {
    _alarmChannel.setMethodCallHandler((call) async {
      if (call.method == 'alarmTriggered') {
        final arguments = call.arguments;

        if (arguments is Map) {
          final data = Map<String, dynamic>.from(arguments);
          await _openNativeAlarm(data);
        }
      }
    });

    // Retrieve alarm data received before Flutter was ready.
    final pending = await _alarmChannel.invokeMethod<dynamic>(
      'getPendingAlarm',
    );

    if (pending is Map) {
      final data = Map<String, dynamic>.from(pending);
      await _openNativeAlarm(data);
    }
  } catch (e, stackTrace) {
    debugPrint('Native alarm bridge error: $e');
    debugPrintStack(stackTrace: stackTrace);
  }
}

// Re-check for an alarm that arrived while Flutter was paused/not ready.
Future<void> _checkPendingNativeAlarm() async {
  try {
    final pending = await _alarmChannel.invokeMethod<dynamic>(
      'getPendingAlarm',
    );

    if (pending is Map) {
      await _openNativeAlarm(Map<String, dynamic>.from(pending));
    }
  } catch (e) {
    debugPrint('Pending alarm check error: $e');
  }
}

Future<void> _initializeNotifications() async {
  try {
    await NotificationService.instance.init(
      onTap: (response) {
        final payload = response.payload;

        if (payload != null && payload.isNotEmpty) {
          unawaited(_openRingingScreen(payload));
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

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _processPendingAlarms();
      });
    }
  } catch (e, stackTrace) {
    debugPrint('Notification initialization error: $e');
    debugPrintStack(stackTrace: stackTrace);
  }
}

String _formatOccurrenceKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');

  return '$year-$month-$day';
}

DateTime? _getNotificationOccurrence(
    Map<String, dynamic> data,
    ) {
  final hour = data['hour'];
  final minute = data['minute'];
  final repeatDays = data['repeatDays'];

  if (hour is! int ||
      minute is! int ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59 ||
      repeatDays is! List) {
    return null;
  }

  final now = DateTime.now();

  final validDays = repeatDays
      .whereType<int>()
      .where((day) => day >= 0 && day <= 6)
      .toSet();

  DateTime? occurrence;

  if (validDays.isEmpty) {
    final today = DateTime(
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    occurrence = today.isAfter(now)
        ? today.subtract(const Duration(days: 1))
        : today;
  } else {
    for (var offset = 0; offset <= 7; offset++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day - offset,
        hour,
        minute,
      );

      final dayIndex = candidate.weekday - 1;

      if (validDays.contains(dayIndex) &&
          !candidate.isAfter(now)) {
        occurrence = candidate;
        break;
      }
    }
  }

  if (occurrence == null) return null;

  final age = now.difference(occurrence);

  if (age.isNegative || age > const Duration(hours: 24)) {
    return null;
  }

  return occurrence;
}

Future<void> _acknowledgeNativeAlarm(
    String occurrenceKey,
    ) async {
  try {
    await _alarmChannel.invokeMethod(
      'acknowledgeAlarm',
      {'occurrenceKey': occurrenceKey},
    );
  } catch (e) {
    debugPrint('Native alarm acknowledgement error: $e');
  }
}

Future<void> _openNativeAlarm(
    Map<String, dynamic> data,
    ) async {
  final rawId = data['alarmId'];

  final int? alarmId = rawId is int
      ? rawId
      : int.tryParse(rawId?.toString() ?? '');

  final occurrenceKey = data['occurrenceKey'];

  if (alarmId == null ||
      alarmId < 0 ||
      alarmId > 99999 ||
      occurrenceKey is! String ||
      occurrenceKey.isEmpty) {
    debugPrint('Invalid native alarm information.');
    return;
  }

  // Ignore duplicate events while the same screen is already open.
  if (_ringingScreenOpened &&
      _activeNativeOccurrenceKey == occurrenceKey) {
    await _acknowledgeNativeAlarm(occurrenceKey);
    return;
  }

  // Do not lose an alarm if another alarm is being opened.
  if (_openingAlarm || _ringingScreenOpened) {
    _pendingNativeAlarmData = data;
    return;
  }

  // Lock immediately, before any asynchronous storage operation.
  _openingAlarm = true;

  try {
    final storage = AlarmStorageService();
    final alarms = await storage.loadAlarms();

    Map<String, dynamic>? savedAlarm;

    for (final alarm in alarms) {
      if (alarm['id'] == alarmId) {
        savedAlarm = alarm;
        break;
      }
    }

    if (savedAlarm == null) {
      debugPrint('Alarm $alarmId was not found in storage.');
      // Clear this stale pending alarm so it is not checked again.
      await _acknowledgeNativeAlarm(occurrenceKey);
      return;
    }

    if (savedAlarm['enabled'] != true) {
      debugPrint('Ignoring disabled alarm $alarmId.');
      await _acknowledgeNativeAlarm(occurrenceKey);
      return;
    }

    final alreadyDismissed = await storage.isAlarmDismissed(
      alarmId: alarmId,
      occurrenceKey: occurrenceKey,
    );

    if (alreadyDismissed) {
      debugPrint('Alarm occurrence was already dismissed.');
      await _acknowledgeNativeAlarm(occurrenceKey);
      return;
    }

    final navigator = navKey.currentState;

    if (navigator == null) {
      _pendingNativeAlarmData = data;
      return;
    }

    _ringingScreenOpened = true;
    _activeNativeOccurrenceKey = occurrenceKey;

    // Push the ringing screen immediately.
    final routeFuture = navigator.push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AlarmRingingScreen(
          alarmId: alarmId,
          domain: savedAlarm!['domain'] as String? ?? 'Islamic',
          soundId:
          savedAlarm['soundId'] as String? ?? 'gentle_chimes',
          customSoundPath:
          savedAlarm['customSoundPath'] as String?,
          label: savedAlarm['label'] as String? ?? '',
          occurrenceKey: occurrenceKey,
        ),
      ),
    );

    // Acknowledge only after the route has been pushed.
    await _acknowledgeNativeAlarm(occurrenceKey);

    routeFuture.whenComplete(() {
      _ringingScreenOpened = false;
      _activeNativeOccurrenceKey = null;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _processPendingAlarms();
      });
    });
  } catch (e, stackTrace) {
    _ringingScreenOpened = false;
    _activeNativeOccurrenceKey = null;

    debugPrint('Native alarm screen error: $e');
    debugPrintStack(stackTrace: stackTrace);
  } finally {
    _openingAlarm = false;

    // Process a different alarm that arrived while opening this one.
    if (!_ringingScreenOpened) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _processPendingAlarms();
      });
    }
  }
}

Future<void> _openRingingScreen(String payload) async {
  if (_openingAlarm || _ringingScreenOpened) {
    _pendingAlarmPayload = payload;
    return;
  }

  _openingAlarm = true;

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

    if (alarmId == null || alarmId < 0 || alarmId > 99999) {
      debugPrint('Invalid alarm ID in notification payload.');
      return;
    }

    final occurrence = _getNotificationOccurrence(data);

    if (occurrence == null) {
      debugPrint('Ignoring expired or invalid alarm notification.');
      return;
    }

    final occurrenceKey = _formatOccurrenceKey(occurrence);

    final storage = AlarmStorageService();
    final alarms = await storage.loadAlarms();

    Map<String, dynamic>? savedAlarm;

    for (final alarm in alarms) {
      if (alarm['id'] == alarmId) {
        savedAlarm = alarm;
        break;
      }
    }

    if (savedAlarm == null || savedAlarm['enabled'] != true) {
      debugPrint('Notification belongs to an unavailable alarm.');
      return;
    }

    final alreadyDismissed = await storage.isAlarmDismissed(
      alarmId: alarmId,
      occurrenceKey: occurrenceKey,
    );

    if (alreadyDismissed) {
      debugPrint('This alarm occurrence was already dismissed.');
      return;
    }

    final navigator = navKey.currentState;

    if (navigator == null) {
      _pendingAlarmPayload = payload;
      return;
    }

    _ringingScreenOpened = true;

    final routeFuture = navigator.push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AlarmRingingScreen(
          alarmId: alarmId,
          domain: savedAlarm!['domain'] as String? ??
              data['domain'] as String? ??
              'Islamic',
          soundId: savedAlarm['soundId'] as String? ??
              data['soundId'] as String? ??
              'gentle_chimes',
          customSoundPath:
          savedAlarm['customSoundPath'] as String? ??
              data['customSoundPath'] as String?,
          label: savedAlarm['label'] as String? ??
              data['label'] as String? ??
              '',
          occurrenceKey: occurrenceKey,
        ),
      ),
    );

    routeFuture.whenComplete(() {
      _ringingScreenOpened = false;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _processPendingAlarms();
      });
    });
  } catch (e, stackTrace) {
    _ringingScreenOpened = false;

    debugPrint('Alarm screen error: $e');
    debugPrintStack(stackTrace: stackTrace);
  } finally {
    _openingAlarm = false;

    if (!_ringingScreenOpened) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _processPendingAlarms();
      });
    }
  }
}

void _processPendingAlarms() {
  if (_openingAlarm || _ringingScreenOpened) return;

  final nativeData = _pendingNativeAlarmData;

  if (nativeData != null) {
    _pendingNativeAlarmData = null;
    unawaited(_openNativeAlarm(nativeData));
    return;
  }

  final payload = _pendingAlarmPayload;

  if (payload != null) {
    _pendingAlarmPayload = null;
    unawaited(_openRingingScreen(payload));
  }
}

class MyApp extends StatefulWidget {
  final bool showWelcome;

  const MyApp({
    super.key,
    required this.showWelcome,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _processPendingAlarms();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkPendingNativeAlarm());
    }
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
      home: widget.showWelcome
          ? const WelcomeScreen()
          : const HomeScreen(),
    );
  }
}
