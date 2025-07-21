import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class AlarmService {
  static final AlarmService _instance = AlarmService._internal();
  factory AlarmService() => _instance;
  AlarmService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
  FlutterLocalNotificationsPlugin();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _isAlarmPlaying = false;
  Timer? _alarmTimer;

  // Initialize alarm service
  Future<void> initialize() async {
    // Initialize timezone
    tz.initializeTimeZones();

    // Request permissions
    await _requestPermissions();

    // Initialize notifications
    await _initializeNotifications();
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
    if (response.payload == 'alarm') {
      await playAlarm();
    }
  }

  // Handle iOS local notification
  Future<void> _onDidReceiveLocalNotification(
      int id, String? title, String? body, String? payload) async {
    if (payload == 'alarm') {
      await playAlarm();
    }
  }

  // Set alarm
  Future<void> setAlarm(DateTime alarmTime) async {
    try {
      // Save alarm time locally
      await _saveAlarmTime(alarmTime);

      // Schedule notification
      await _scheduleNotification(alarmTime);

      // Start background timer
      await _startBackgroundTimer(alarmTime);

      print('Alarm set for: ${alarmTime.toString()}');
    } catch (e) {
      print('Error setting alarm: $e');
      throw AlarmException('Failed to set alarm: $e');
    }
  }

  // Save alarm time to local storage
  Future<void> _saveAlarmTime(DateTime alarmTime) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('alarm_time', alarmTime.toIso8601String());
    await prefs.setBool('alarm_enabled', true);
  }

  // Get saved alarm time
  Future<DateTime?> getSavedAlarmTime() async {
    final prefs = await SharedPreferences.getInstance();
    final timeString = prefs.getString('alarm_time');
    final isEnabled = prefs.getBool('alarm_enabled') ?? false;

    if (timeString != null && isEnabled) {
      return DateTime.parse(timeString);
    }
    return null;
  }

  // Schedule notification
  Future<void> _scheduleNotification(DateTime alarmTime) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
    AndroidNotificationDetails(
      'alarm_channel',
      'Alarm Notifications',
      channelDescription: 'Notifications for alarms',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      playSound: false, // We'll handle sound separately
      enableVibration: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
    DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: false, // We'll handle sound separately
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    final tz.TZDateTime scheduledDate = tz.TZDateTime.from(
      alarmTime,
      tz.local,
    );

    await _notificationsPlugin.zonedSchedule(
      0,
      'Alarm',// have to change
      'Time to wake up!', //have to change
      scheduledDate,
      platformChannelSpecifics,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
      UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'alarm',
    );
  }

  // Start background timer
  Future<void> _startBackgroundTimer(DateTime alarmTime) async {
    _alarmTimer?.cancel();

    final Duration difference = alarmTime.difference(DateTime.now());

    if (difference.isNegative) {
      return; // Alarm time has passed
    }

    _alarmTimer = Timer(difference, () async {
      await playAlarm();
    });
  }

  // Play alarm sound
  Future<void> playAlarm() async {
    if (_isAlarmPlaying) return;

    _isAlarmPlaying = true;

    try {
      // Keep screen awake
      await WakelockPlus.enable();

      // Play alarm sound in loop
      await _audioPlayer.play(AssetSource('sounds/alarm.mp3'));
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);

      // Auto stop after 10 minutes
      Timer(const Duration(minutes: 10), () {
        stopAlarm();
      });

    } catch (e) {
      print('Error playing alarm: $e');
      _isAlarmPlaying = false;
    }
  }

  // Stop alarm
  Future<void> stopAlarm() async {
    if (!_isAlarmPlaying) return;

    _isAlarmPlaying = false;

    try {
      await _audioPlayer.stop();
      await WakelockPlus.disable();

      // Clear notification
      await _notificationsPlugin.cancel(0);

      // Disable saved alarm
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('alarm_enabled', false);

    } catch (e) {
      print('Error stopping alarm: $e');
    }
  }

  // Cancel alarm
  Future<void> cancelAlarm() async {
    _alarmTimer?.cancel();
    await _notificationsPlugin.cancel(0);
    await stopAlarm();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('alarm_enabled', false);
  }

  // Check if alarm is currently playing
  bool get isAlarmPlaying => _isAlarmPlaying;

  // Restore alarm on app restart
  Future<void> restoreAlarm() async {
    final savedTime = await getSavedAlarmTime();
    if (savedTime != null && savedTime.isAfter(DateTime.now())) {
      await _startBackgroundTimer(savedTime);
    }
  }
}

class AlarmException implements Exception {
  final String message;
  AlarmException(this.message);

  @override
  String toString() => 'AlarmException: $message';
}