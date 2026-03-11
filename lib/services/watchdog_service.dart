import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

class WatchdogService {
  static Future<void> initializeWatchdog() async {
    await AndroidAlarmManager.initialize();

    await AndroidAlarmManager.periodic(
      const Duration(minutes: 1),
      0, 
      _watchdogCallback,
      exact: false, // CRITICAL FIX: Set to false to prevent Android 14 crashes!
      wakeup: true,
      rescheduleOnReboot: true,
    );
  }

  @pragma('vm:entry-point')
  static Future<void> _watchdogCallback() async {
    final service = FlutterBackgroundService();
    bool isRunning = await service.isRunning();
    
    if (!isRunning) {
      service.startService();
    }
  }
}