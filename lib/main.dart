import 'dart:async';
import 'package:flutter/material.dart';
import 'alaram_service.dart';
import 'alarm_screen.dart';


void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize alarm service
  final alarmService = AlarmService();
  await alarmService.initialize();

  // // Restore any existing alarms  //previous part
  // await alarmService.restoreAlarm();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Alarm App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: const AlarmScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}