import 'package:flutter/material.dart';
import 'package:usage_stats/usage_stats.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

Future<void> requestPermissions() async {
  // Request Usage Access
  bool? isUsageGranted = await UsageStats.checkUsagePermission();
  if (isUsageGranted != true) {
    await UsageStats.grantUsagePermission();
  }

  // Request Overlay Permission
  bool? isOverlayGranted = await FlutterOverlayWindow.isPermissionGranted();
  if (!isOverlayGranted) {
    await FlutterOverlayWindow.requestPermission();
  }
}