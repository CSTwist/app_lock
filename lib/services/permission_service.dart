import 'package:usage_stats/usage_stats.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  static Future<void> requestAllPermissions() async {
    // 1. Request Usage Access (To monitor opened apps)
    bool? isUsageGranted = await UsageStats.checkUsagePermission();
    if (isUsageGranted != true) {
      await UsageStats.grantUsagePermission();
    }

    // 2. Request Display Over Other Apps (Required to launch Intents from background)
    if (!await Permission.systemAlertWindow.isGranted) {
      await Permission.systemAlertWindow.request();
    }

    // 3. CRITICAL ANDROID 13+ FIX: Request Notification Permission
    // Without this, the Foreground Service will crash on modern Android devices
    if (!await Permission.notification.isGranted) {
      await Permission.notification.request();
    }
    
    // 4. Request Exact Alarms (Good practice for Android 12+)
    if (!await Permission.scheduleExactAlarm.isGranted) {
      await Permission.scheduleExactAlarm.request();
    }
  }
}