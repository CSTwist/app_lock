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
  
  // UPDATE THIS to your actual package name from build.gradle!
  const String myPackageName = 'com.example.app_lock';

  // --- THE SECURITY SHIELD ---
  // These apps will ALWAYS require a fingerprint, protecting your app from being killed or uninstalled.
  final List<String> mandatoryProtectedApps = [
    'com.android.settings',                  // Prevents accessing "Force Stop" or "Clear Data"
    'com.android.vending',                   // Play Store (Prevents uninstalling from the store)
    'com.google.android.packageinstaller',   // Prevents uninstalling from the home screen
    myPackageName,                           // Always protect the App Locker itself
  ];

  // Timer 1: Sync disk data to memory every 3 seconds
  Timer.periodic(const Duration(seconds: 3), (timer) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    lockedAppsCache = (prefs.getStringList('locked_apps') ?? []).toSet();
  });

  // Timer 2: Check current app every 1.5 seconds
  Timer.periodic(const Duration(milliseconds: 1500), (timer) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    Set<String> unlockedSession = (prefs.getStringList('unlocked_session') ?? []).toSet();
    
    // FETCH THE CURRENT LOCK SCREEN STATE
    bool isLockScreenShowing = prefs.getBool('show_lock_screen') ?? false;

    DateTime endDate = DateTime.now();
    DateTime startDate = endDate.subtract(const Duration(seconds: 5));
    List<EventUsageInfo> events = await UsageStats.queryEvents(startDate, endDate);

    if (events.isNotEmpty) {
      // Detect when the phone screen turns off (Event '16') or Lock Screen shows ('17' or '26')
      bool screenTurnedOff = events.any((e) => e.eventType == '16' || e.eventType == '17' || e.eventType == '26');
      
      if (screenTurnedOff) {
        await prefs.setStringList('unlocked_session', []); // Clear session memory
        unlockedSession.clear();
        lastForegroundApp = null; // Reset tracker so apps instantly lock again
      }

      // Find the latest app that moved to the foreground (Event '1')
      EventUsageInfo? latestEvent = events.lastWhere(
        (event) => event.eventType == '1',
        orElse: () => EventUsageInfo(),
      );

      String? currentApp = latestEvent.packageName;

      if (currentApp != null && currentApp != lastForegroundApp) {
        lastForegroundApp = currentApp;

        // Check if the app is in the user's custom list OR the mandatory system protection list
        bool isAppProtected = lockedAppsCache.contains(currentApp) || mandatoryProtectedApps.contains(currentApp);

        // Trigger ONLY if the app is protected AND not currently in the unlocked session memory
        if (isAppProtected && !unlockedSession.contains(currentApp)) {
          
          // THE FIX: Do not overwrite the target app if the lock screen is ALREADY actively waiting for a fingerprint!
          if (!isLockScreenShowing) {
            await prefs.setString('currently_locking_app', currentApp);
            await prefs.setBool('show_lock_screen', true);

            const AndroidIntent intent = AndroidIntent(
              action: 'android.intent.action.MAIN',
              package: myPackageName,
              componentName: '$myPackageName.MainActivity',
              flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
            );
            await intent.launch();
          }
        }
      }
    }
  });
}