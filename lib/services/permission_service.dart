import 'package:usage_stats/usage_stats.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  static Future<void> requestAllPermissions() async {
    // 1. Request Usage Access (To monitor opened apps)
    bool? isUsageGranted = await UsageStats.checkUsagePermission();
    if (isUsageGranted != true) {
      await UsageStats.grantUsagePermission();
    }

    // 2. Request Display Over Other Apps (Required to launch Intents from background in Android 10+)
    if (!await Permission.systemAlertWindow.isGranted) {
      await Permission.systemAlertWindow.request();
    }
  }
}