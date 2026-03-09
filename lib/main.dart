import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_device_apps/flutter_device_apps.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';
import 'background_service.dart';
import 'request_permissions.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await requestPermissions();
  await initializeService();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

// We use WidgetsBindingObserver to detect when the app is brought to the foreground
class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkLockState(); // Check immediately on startup
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkLockState(); // Check again whenever resumed from background
    }
  }

  Future<void> _checkLockState() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    bool showLock = prefs.getBool('show_lock_screen') ?? false;

    if (showLock) {
      // Push the lock screen over the UI
      navigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => const LockScreen()),
      );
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
      navigatorKey: navigatorKey, // Allows us to navigate from outside the build context
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueAccent)),
      home: const AppListScreen(),
    );
  }
}

// --- PITCH BLACK LOCK SCREEN WIDGET ---
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final LocalAuthentication auth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    _authenticate();
  }

  Future<void> _authenticate() async {
    try {
      bool authenticated = await auth.authenticate(
        localizedReason: 'Scan your fingerprint to unlock the app',
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: true),
      );

      if (authenticated) {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool('show_lock_screen', false);
        
        // Crucial: SystemNavigator.pop() closes the App Locker, 
        // revealing the locked app right underneath it!
        SystemNavigator.pop(); 
      }
    } catch (e) {
      print("Auth error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Prevents the user from bypassing the lock using the back button!
      child: Scaffold(
        backgroundColor: Colors.black, // Pitch black screen
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock, size: 80, color: Colors.white),
              const SizedBox(height: 20),
              const Text("App Locked", style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 40),
              ElevatedButton.icon(
                icon: const Icon(Icons.fingerprint),
                label: const Text("Unlock with Fingerprint"),
                onPressed: _authenticate,
              )
            ],
          ),
        ),
      ),
    );
  }
}

// --- ORIGINAL APP LIST SCREEN ---
class AppListScreen extends StatefulWidget {
  const AppListScreen({super.key});

  @override
  State<AppListScreen> createState() => _AppListScreenState();
}

class _AppListScreenState extends State<AppListScreen> {
  List<AppInfo> _installedApps = [];
  List<String> _lockedAppPackages = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAppsAndPreferences();
  }

  Future<void> _loadAppsAndPreferences() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String> savedLockedApps = prefs.getStringList('locked_apps') ?? [];

    List<AppInfo> apps = await FlutterDeviceApps.listApps(
      includeIcons: true, includeSystem: true, onlyLaunchable: true,
    );
    apps.sort((a, b) => (a.appName ?? '').toLowerCase().compareTo((b.appName ?? '').toLowerCase()));

    setState(() {
      _installedApps = apps;
      _lockedAppPackages = savedLockedApps;
      _isLoading = false;
    });
  }

  Future<void> _toggleAppLock(String packageName, bool lock) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      lock ? _lockedAppPackages.add(packageName) : _lockedAppPackages.remove(packageName);
    });
    await prefs.setStringList('locked_apps', _lockedAppPackages);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Select Apps to Lock'), backgroundColor: Theme.of(context).colorScheme.inversePrimary),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : ListView.builder(
            itemCount: _installedApps.length,
            itemBuilder: (context, index) {
              AppInfo app = _installedApps[index];
              String appName = app.appName ?? 'Unknown App';
              String packageName = app.packageName ?? 'unknown.package';
              bool isLocked = _lockedAppPackages.contains(packageName);

              return ListTile(
                leading: app.iconBytes != null ? Image.memory(app.iconBytes!, width: 40, height: 40) : const Icon(Icons.android, size: 40),
                title: Text(appName, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(packageName, style: const TextStyle(fontSize: 12)),
                trailing: Switch(
                  value: isLocked,
                  onChanged: (bool value) {
                    if (packageName != 'unknown.package') _toggleAppLock(packageName, value);
                  },
                ),
              );
            },
          ),
    );
  }
}