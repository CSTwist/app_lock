import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:usage_stats/usage_stats.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

Future<void> initializeService() async {
  final service = FlutterBackgroundService();
  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: true,
      isForegroundMode: true,
    ),
    iosConfiguration: IosConfiguration(),
  );
  service.startService();
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();

  String? lastForegroundApp;

  Timer.periodic(const Duration(seconds: 1), (timer) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.reload(); 
    List<String> lockedApps = prefs.getStringList('locked_apps') ?? [];

    DateTime endDate = DateTime.now();
    DateTime startDate = endDate.subtract(const Duration(seconds: 10));
    List<EventUsageInfo> events = await UsageStats.queryEvents(startDate, endDate);

    if (events.isNotEmpty) {
      EventUsageInfo? latestEvent = events.lastWhere(
        (event) => event.eventType == '1',
        orElse: () => EventUsageInfo(),
      );

      String? currentApp = latestEvent.packageName;

      // Trigger if the app is in the locked list
      if (currentApp != null && lockedApps.contains(currentApp) && currentApp != lastForegroundApp) {
        lastForegroundApp = currentApp;
        
        // 1. Save a flag telling the main app to show the lock screen
        await prefs.setBool('show_lock_screen', true);

        // 2. Bring OUR app to the foreground over the locked app
        const AndroidIntent intent = AndroidIntent(
          action: 'android.intent.action.MAIN',
          package: 'com.example.app_lock', // Your app's package name
          componentName: 'com.example.app_lock.MainActivity',
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        );
        await intent.launch();
        
      } else if (currentApp != null && currentApp != 'com.example.app_lock') {
        lastForegroundApp = currentApp; 
      }
    }
  });
}