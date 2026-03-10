import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

class WatchdogService {
  static Future<void> initializeWatchdog() async {
    await AndroidAlarmManager.initialize();

    // Sets a repeating alarm that checks the app's pulse every 1 minute.
    // If the app is dead, the Android OS will forcefully wake it up!
    await AndroidAlarmManager.periodic(
      const Duration(minutes: 1),
      0, // Alarm ID
      _watchdogCallback,
      exact: true,
      wakeup: true,
      rescheduleOnReboot: true,
    );
  }

  // This must be a top-level or static function to run in the background
  @pragma('vm:entry-point')
  static Future<void> _watchdogCallback() async {
    final service = FlutterBackgroundService();
    bool isRunning = await service.isRunning();
    
    if (!isRunning) {
      // Resurrection: The user clicked "Stop", so we turn it right back on.
      service.startService();
    }
  }
}