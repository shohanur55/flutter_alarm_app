import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

// Alarm Model
class AlarmData {
  final String id;
  final String title;
  final TimeOfDay time;
  final bool isEnabled;
  final bool isRecurring;
  final List<int> selectedDays; // 1=Monday, 2=Tuesday, ..., 7=Sunday
  final DateTime? oneTimeDate; // For one-time alarms
  final DateTime createdAt;

  AlarmData({
    required this.id,
    required this.title,
    required this.time,
    required this.isEnabled,
    required this.isRecurring,
    required this.selectedDays,
    this.oneTimeDate,
    required this.createdAt,
  });

  // Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'hour': time.hour,
      'minute': time.minute,
      'isEnabled': isEnabled,
      'isRecurring': isRecurring,
      'selectedDays': selectedDays,
      'oneTimeDate': oneTimeDate?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  // Create from JSON
  factory AlarmData.fromJson(Map<String, dynamic> json) {
    return AlarmData(
      id: json['id'],
      title: json['title'],
      time: TimeOfDay(hour: json['hour'], minute: json['minute']),
      isEnabled: json['isEnabled'],
      isRecurring: json['isRecurring'],
      selectedDays: List<int>.from(json['selectedDays']),
      oneTimeDate: json['oneTimeDate'] != null
          ? DateTime.parse(json['oneTimeDate'])
          : null,
      createdAt: DateTime.parse(json['createdAt']),
    );
  }

  // Create copy with modified fields
  AlarmData copyWith({
    String? id,
    String? title,
    TimeOfDay? time,
    bool? isEnabled,
    bool? isRecurring,
    List<int>? selectedDays,
    DateTime? oneTimeDate,
    DateTime? createdAt,
  }) {
    return AlarmData(
      id: id ?? this.id,
      title: title ?? this.title,
      time: time ?? this.time,
      isEnabled: isEnabled ?? this.isEnabled,
      isRecurring: isRecurring ?? this.isRecurring,
      selectedDays: selectedDays ?? this.selectedDays,
      oneTimeDate: oneTimeDate ?? this.oneTimeDate,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  // Get next alarm time
  DateTime? getNextAlarmTime() {
    final now = DateTime.now();

    if (!isEnabled) return null;

    if (!isRecurring && oneTimeDate != null) {
      final alarmDateTime = DateTime(
        oneTimeDate!.year,
        oneTimeDate!.month,
        oneTimeDate!.day,
        time.hour,
        time.minute,
      );
      return alarmDateTime.isAfter(now) ? alarmDateTime : null;
    }

    if (isRecurring && selectedDays.isNotEmpty) {
      final currentWeekday = now.weekday;

      // Check if alarm should ring today
      if (selectedDays.contains(currentWeekday)) {
        final todayAlarm = DateTime(now.year, now.month, now.day, time.hour, time.minute);
        if (todayAlarm.isAfter(now)) {
          return todayAlarm;
        }
      }

      // Find next day in the week
      for (int i = 1; i <= 7; i++) {
        final checkDay = (currentWeekday + i - 1) % 7 + 1;
        if (selectedDays.contains(checkDay)) {
          final nextAlarm = now.add(Duration(days: i));
          return DateTime(nextAlarm.year, nextAlarm.month, nextAlarm.day, time.hour, time.minute);
        }
      }
    }

    return null;
  }
}

// Enhanced Alarm Service
class AlarmService {
  static final AlarmService _instance = AlarmService._internal();
  factory AlarmService() => _instance;
  AlarmService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
  FlutterLocalNotificationsPlugin();
  final AudioPlayer _audioPlayer = AudioPlayer();

  List<AlarmData> _alarms = [];
  bool _isAlarmPlaying = false;
  String? _playingAlarmId;
  Timer? _backgroundTimer;

  // Getters
  List<AlarmData> get alarms => _alarms;
  bool get isAlarmPlaying => _isAlarmPlaying;
  String? get playingAlarmId => _playingAlarmId;

  // Initialize alarm service
  Future<void> initialize() async {
    tz.initializeTimeZones();
    await _requestPermissions();
    await _initializeNotifications();
    await loadAlarms();
    await _startBackgroundCheck();
  }

  // Request necessary permissions
  Future<void> _requestPermissions() async {
    if (Platform.isAndroid) {
      await Permission.notification.request();
      await Permission.ignoreBatteryOptimizations.request();
      await Permission.scheduleExactAlarm.request();
    } else if (Platform.isIOS) {
      await Permission.notification.request();
    }
  }

  // Initialize notifications
  Future<void> _initializeNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    final DarwinInitializationSettings initializationSettingsIOS =
    DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      onDidReceiveLocalNotification: _onDidReceiveLocalNotification,
    );

    final InitializationSettings initializationSettings =
    InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );
  }

  // Handle notification tap
  Future<void> _onNotificationTapped(NotificationResponse response) async {
    if (response.payload?.startsWith('alarm_') == true) {
      final alarmId = response.payload!.substring(6);
      await playAlarm(alarmId);
    }
  }

  // Handle iOS local notification
  Future<void> _onDidReceiveLocalNotification(
      int id, String? title, String? body, String? payload) async {
    if (payload?.startsWith('alarm_') == true) {
      final alarmId = payload!.substring(6);
      await playAlarm(alarmId);
    }
  }

  // Load alarms from storage
  Future<void> loadAlarms() async {
    final prefs = await SharedPreferences.getInstance();
    final alarmsJson = prefs.getStringList('alarms') ?? [];

    _alarms = alarmsJson.map((json) {
      final map = jsonDecode(json) as Map<String, dynamic>;
      return AlarmData.fromJson(map);
    }).toList();
  }

  // Save alarms to storage
  Future<void> _saveAlarms() async {
    final prefs = await SharedPreferences.getInstance();
    final alarmsJson = _alarms.map((alarm) => jsonEncode(alarm.toJson())).toList();
    await prefs.setStringList('alarms', alarmsJson);
  }

  // Add new alarm
  Future<String> addAlarm(AlarmData alarm) async {
    _alarms.add(alarm);
    await _saveAlarms();
    await _scheduleAllNotifications();
    return alarm.id;
  }

  // Update alarm
  Future<void> updateAlarm(AlarmData updatedAlarm) async {
    final index = _alarms.indexWhere((alarm) => alarm.id == updatedAlarm.id);
    if (index != -1) {
      _alarms[index] = updatedAlarm;
      await _saveAlarms();
      await _scheduleAllNotifications();
    }
  }

  // Delete alarm
  Future<void> deleteAlarm(String alarmId) async {
    _alarms.removeWhere((alarm) => alarm.id == alarmId);
    await _saveAlarms();
    await _scheduleAllNotifications();
  }

  // Toggle alarm on/off
  Future<void> toggleAlarm(String alarmId) async {
    final index = _alarms.indexWhere((alarm) => alarm.id == alarmId);
    if (index != -1) {
      _alarms[index] = _alarms[index].copyWith(isEnabled: !_alarms[index].isEnabled);
      await _saveAlarms();
      await _scheduleAllNotifications();
    }
  }

  // Schedule all notifications
  Future<void> _scheduleAllNotifications() async {
    await _notificationsPlugin.cancelAll();

    int notificationId = 1;
    for (final alarm in _alarms.where((a) => a.isEnabled)) {
      final nextTime = alarm.getNextAlarmTime();
      if (nextTime != null) {
        await _scheduleNotification(alarm, nextTime, notificationId++);

        // For recurring alarms, schedule next week's alarm too
        if (alarm.isRecurring) {
          final nextWeekTime = nextTime.add(const Duration(days: 7));
          await _scheduleNotification(alarm, nextWeekTime, notificationId++);
        }
      }
    }
  }

  // Schedule individual notification
  Future<void> _scheduleNotification(AlarmData alarm, DateTime alarmTime, int notificationId) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
    AndroidNotificationDetails(
      'alarm_channel',
      'Alarm Notifications',
      channelDescription: 'Notifications for alarms',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      playSound: false,
      enableVibration: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
    DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: false,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    final tz.TZDateTime scheduledDate = tz.TZDateTime.from(alarmTime, tz.local);

    await _notificationsPlugin.zonedSchedule(
      notificationId,
      'Alarm: ${alarm.title}',
      'Time to wake up!',
      scheduledDate,
      platformChannelSpecifics,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
      UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'alarm_${alarm.id}',
    );
  }

  // Start background timer for checking alarms
  Future<void> _startBackgroundCheck() async {
    _backgroundTimer?.cancel();

    _backgroundTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      final now = DateTime.now();

      for (final alarm in _alarms.where((a) => a.isEnabled)) {
        final nextTime = alarm.getNextAlarmTime();
        if (nextTime != null) {
          final difference = nextTime.difference(now).inSeconds;

          // If alarm should ring within 5 seconds
          if (difference <= 5 && difference >= 0) {
            await playAlarm(alarm.id);

            // If it's a one-time alarm, disable it
            if (!alarm.isRecurring) {
              await updateAlarm(alarm.copyWith(isEnabled: false));
            }
            break;
          }
        }
      }
    });
  }

  // Play alarm sound
  Future<void> playAlarm(String alarmId) async {
    if (_isAlarmPlaying && _playingAlarmId == alarmId) return;

    // Stop any currently playing alarm
    if (_isAlarmPlaying) {
      await stopAlarm();
    }

    _isAlarmPlaying = true;
    _playingAlarmId = alarmId;

    try {
      await WakelockPlus.enable();
      await _audioPlayer.play(AssetSource('sounds/alarm.mp3'));
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);

      // Auto stop after 10 minutes
      Timer(const Duration(minutes: 10), () {
        if (_playingAlarmId == alarmId) {
          stopAlarm();
        }
      });
    } catch (e) {
      print('Error playing alarm: $e');
      _isAlarmPlaying = false;
      _playingAlarmId = null;
    }
  }

  // Stop alarm
  Future<void> stopAlarm() async {
    if (!_isAlarmPlaying) return;

    _isAlarmPlaying = false;
    _playingAlarmId = null;

    try {
      await _audioPlayer.stop();
      await WakelockPlus.disable();
      await _notificationsPlugin.cancelAll();
      await _scheduleAllNotifications(); // Reschedule for next time
    } catch (e) {
      print('Error stopping alarm: $e');
    }
  }

  // Get next upcoming alarm
  AlarmData? getNextAlarm() {
    AlarmData? nextAlarm;
    DateTime? nextTime;

    for (final alarm in _alarms.where((a) => a.isEnabled)) {
      final alarmTime = alarm.getNextAlarmTime();
      if (alarmTime != null) {
        if (nextTime == null || alarmTime.isBefore(nextTime)) {
          nextTime = alarmTime;
          nextAlarm = alarm;
        }
      }
    }

    return nextAlarm;
  }

  // Dispose resources
  void dispose() {
    _backgroundTimer?.cancel();
    _audioPlayer.dispose();
  }
}

// Exception class
class AlarmException implements Exception {
  final String message;
  AlarmException(this.message);

  @override
  String toString() => 'AlarmException: $message';
}



// import 'dart:async';
// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// import 'package:timezone/timezone.dart' as tz;
// import 'package:timezone/data/latest.dart' as tz;
// import 'package:audioplayers/audioplayers.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import 'package:permission_handler/permission_handler.dart';
// import 'package:wakelock_plus/wakelock_plus.dart';
//
// class AlarmService {
//   static final AlarmService _instance = AlarmService._internal();
//   factory AlarmService() => _instance;
//   AlarmService._internal();
//
//   final FlutterLocalNotificationsPlugin _notificationsPlugin =
//   FlutterLocalNotificationsPlugin();
//   final AudioPlayer _audioPlayer = AudioPlayer();
//
//   bool _isAlarmPlaying = false;
//   Timer? _alarmTimer;
//
//   // Initialize alarm service
//   Future<void> initialize() async {
//     // Initialize timezone
//     tz.initializeTimeZones();
//
//     // Request permissions
//     await _requestPermissions();
//
//     // Initialize notifications
//     await _initializeNotifications();
//   }
//
//   // Request necessary permissions
//   Future<void> _requestPermissions() async {
//     if (Platform.isAndroid) {
//       await Permission.notification.request();
//       await Permission.ignoreBatteryOptimizations.request();
//       await Permission.scheduleExactAlarm.request();
//     } else if (Platform.isIOS) {
//       await Permission.notification.request();
//     }
//   }
//
//   // Initialize notifications
//   Future<void> _initializeNotifications() async {
//     const AndroidInitializationSettings initializationSettingsAndroid =
//     AndroidInitializationSettings('@mipmap/ic_launcher');
//
//     final DarwinInitializationSettings initializationSettingsIOS =
//     DarwinInitializationSettings(
//       requestAlertPermission: true,
//       requestBadgePermission: true,
//       requestSoundPermission: true,
//       onDidReceiveLocalNotification: _onDidReceiveLocalNotification,
//     );
//
//     final InitializationSettings initializationSettings =
//     InitializationSettings(
//       android: initializationSettingsAndroid,
//       iOS: initializationSettingsIOS,
//     );
//
//     await _notificationsPlugin.initialize(
//       initializationSettings,
//       onDidReceiveNotificationResponse: _onNotificationTapped,
//     );
//   }
//
//   // Handle notification tap
//   Future<void> _onNotificationTapped(NotificationResponse response) async {
//     if (response.payload == 'alarm') {
//       await playAlarm();
//     }
//   }
//
//   // Handle iOS local notification
//   Future<void> _onDidReceiveLocalNotification(
//       int id, String? title, String? body, String? payload) async {
//     if (payload == 'alarm') {
//       await playAlarm();
//     }
//   }
//
//   // Set alarm
//   Future<void> setAlarm(DateTime alarmTime) async {
//     try {
//       // Save alarm time locally
//       await _saveAlarmTime(alarmTime);
//
//       // Schedule notification
//       await _scheduleNotification(alarmTime);
//
//       // Start background timer
//       await _startBackgroundTimer(alarmTime);
//
//       print('Alarm set for: ${alarmTime.toString()}');
//     } catch (e) {
//       print('Error setting alarm: $e');
//       throw AlarmException('Failed to set alarm: $e');
//     }
//   }
//
//   // Save alarm time to local storage
//   Future<void> _saveAlarmTime(DateTime alarmTime) async {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.setString('alarm_time', alarmTime.toIso8601String());
//     await prefs.setBool('alarm_enabled', true);
//   }
//
//   // Get saved alarm time
//   Future<DateTime?> getSavedAlarmTime() async {
//     final prefs = await SharedPreferences.getInstance();
//     final timeString = prefs.getString('alarm_time');
//     final isEnabled = prefs.getBool('alarm_enabled') ?? false;
//
//     if (timeString != null && isEnabled) {
//       return DateTime.parse(timeString);
//     }
//     return null;
//   }
//
//   // Schedule notification
//   Future<void> _scheduleNotification(DateTime alarmTime) async {
//     const AndroidNotificationDetails androidPlatformChannelSpecifics =
//     AndroidNotificationDetails(
//       'alarm_channel',
//       'Alarm Notifications',
//       channelDescription: 'Notifications for alarms',
//       importance: Importance.max,
//       priority: Priority.high,
//       fullScreenIntent: true,
//       category: AndroidNotificationCategory.alarm,
//       playSound: false, // We'll handle sound separately
//       enableVibration: true,
//     );
//
//     const DarwinNotificationDetails iOSPlatformChannelSpecifics =
//     DarwinNotificationDetails(
//       presentAlert: true,
//       presentBadge: true,
//       presentSound: false, // We'll handle sound separately
//     );
//
//     const NotificationDetails platformChannelSpecifics = NotificationDetails(
//       android: androidPlatformChannelSpecifics,
//       iOS: iOSPlatformChannelSpecifics,
//     );
//
//     final tz.TZDateTime scheduledDate = tz.TZDateTime.from(
//       alarmTime,
//       tz.local,
//     );
//
//     await _notificationsPlugin.zonedSchedule(
//       0,
//       'Alarm',
//       'Time to wake up!',
//       scheduledDate,
//       platformChannelSpecifics,
//       androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
//       uiLocalNotificationDateInterpretation:
//       UILocalNotificationDateInterpretation.absoluteTime,
//       payload: 'alarm',
//     );
//   }
//
//   // Start background timer
//   Future<void> _startBackgroundTimer(DateTime alarmTime) async {
//     _alarmTimer?.cancel();
//
//     final Duration difference = alarmTime.difference(DateTime.now());
//
//     if (difference.isNegative) {
//       return; // Alarm time has passed
//     }
//
//     _alarmTimer = Timer(difference, () async {
//       await playAlarm();
//     });
//   }
//
//   // Play alarm sound
//   Future<void> playAlarm() async {
//     if (_isAlarmPlaying) return;
//
//     _isAlarmPlaying = true;
//
//     try {
//       // Keep screen awake
//       await WakelockPlus.enable();
//
//       // Play alarm sound in loop
//       await _audioPlayer.play(AssetSource('sounds/alarm.mp3'));
//       await _audioPlayer.setReleaseMode(ReleaseMode.loop);
//
//       // Auto stop after 10 minutes
//       Timer(const Duration(minutes: 10), () {
//         stopAlarm();
//       });
//
//     } catch (e) {
//       print('Error playing alarm: $e');
//       _isAlarmPlaying = false;
//     }
//   }
//
//   // Stop alarm
//   Future<void> stopAlarm() async {
//     if (!_isAlarmPlaying) return;
//
//     _isAlarmPlaying = false;
//
//     try {
//       await _audioPlayer.stop();
//       await WakelockPlus.disable();
//
//       // Clear notification
//       await _notificationsPlugin.cancel(0);
//
//       // Disable saved alarm
//       final prefs = await SharedPreferences.getInstance();
//       await prefs.setBool('alarm_enabled', false);
//
//     } catch (e) {
//       print('Error stopping alarm: $e');
//     }
//   }
//
//   // Cancel alarm
//   Future<void> cancelAlarm() async {
//     _alarmTimer?.cancel();
//     await _notificationsPlugin.cancel(0);
//     await stopAlarm();
//
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.setBool('alarm_enabled', false);
//   }
//
//   // Check if alarm is currently playing
//   bool get isAlarmPlaying => _isAlarmPlaying;
//
//   // Restore alarm on app restart
//   Future<void> restoreAlarm() async {
//     final savedTime = await getSavedAlarmTime();
//     if (savedTime != null && savedTime.isAfter(DateTime.now())) {
//       await _startBackgroundTimer(savedTime);
//     }
//   }
// }
//
// class AlarmException implements Exception {
//   final String message;
//   AlarmException(this.message);
//
//   @override
//   String toString() => 'AlarmException: $message';
// }