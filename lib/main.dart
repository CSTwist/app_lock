import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/app_list_screen.dart';
import 'screens/lock_screen.dart';
import 'services/background_service.dart';
import 'services/permission_service.dart';
import 'services/watchdog_service.dart'; // <-- IMPORT THE WATCHDOG

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [
    SystemUiOverlay.top,
    SystemUiOverlay.bottom
  ]);
  
  await PermissionService.requestAllPermissions();
  await BackgroundServiceManager.initializeService();
  
  // Initialize the Watchdog to resurrect the app if killed!
  await WatchdogService.initializeWatchdog();

  runApp(const AppLocker());
}

class AppLocker extends StatefulWidget {
  const AppLocker({super.key});

  @override
  State<AppLocker> createState() => _AppLockerState();
}

class _AppLockerState extends State<AppLocker> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  bool _isLockScreenShowing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkIfLockScreenNeeded();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkIfLockScreenNeeded();
    }
  }

  Future<void> _checkIfLockScreenNeeded() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    bool showLock = prefs.getBool('show_lock_screen') ?? false;

    if (showLock && !_isLockScreenShowing) {
      _isLockScreenShowing = true;
      
      await navigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => const LockScreen()),
      );
      
      _isLockScreenShowing = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'App Locker',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo), useMaterial3: true),
      home: const AppListScreen(),
    );
  }
}