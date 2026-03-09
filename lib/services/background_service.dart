import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:usage_stats/usage_stats.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

class BackgroundServiceManager {
  static Future<void> initializeService() async {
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
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();

  String? lastForegroundApp;
  Set<String> lockedAppsCache = {};
  
  // Timer 1: Sync disk data to memory every 3 seconds (Saves Battery!)
  Timer.periodic(const Duration(seconds: 3), (timer) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    lockedAppsCache = (prefs.getStringList('locked_apps') ?? []).toSet();
  });

  // Timer 2: Check current app every 1.5 seconds (Fast but battery friendly)
  Timer.periodic(const Duration(milliseconds: 1500), (timer) async {
    DateTime endDate = DateTime.now();
    DateTime startDate = endDate.subtract(const Duration(seconds: 5));
    List<EventUsageInfo> events = await UsageStats.queryEvents(startDate, endDate);

    if (events.isNotEmpty) {
      EventUsageInfo? latestEvent = events.lastWhere(
        (event) => event.eventType == '1', // 1 = moved to foreground
        orElse: () => EventUsageInfo(),
      );

      String? currentApp = latestEvent.packageName;

      // O(1) Lookup using Set
      if (currentApp != null && lockedAppsCache.contains(currentApp) && currentApp != lastForegroundApp) {
        lastForegroundApp = currentApp;
        
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool('show_lock_screen', true);

        // Bring the Flutter app to the front
        const AndroidIntent intent = AndroidIntent(
          action: 'android.intent.action.MAIN',
          package: 'com.example.app_lock', // REPLACE WITH YOUR PACKAGE NAME
          componentName: 'com.example.app_lock.MainActivity',
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        );
        await intent.launch();
        
      } else if (currentApp != null && currentApp != 'com.example.app_lock') { // REPLACE WITH YOUR PACKAGE NAME
        lastForegroundApp = currentApp; 
      }
    }
  });
}