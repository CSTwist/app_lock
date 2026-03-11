import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

// 1. ADD THIS IMPORT
import 'package:flutter/services.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final LocalAuthentication auth = LocalAuthentication();
  bool _isAuthenticating = false;
  
  // 2. CREATE THE BRIDGE TO KOTLIN
  static const platform = MethodChannel('com.example.app_lock/app_retain');
  
  // NOTE: If you ever change your package name in build.gradle, update it here!
  final String myPackageName = 'com.example.app_lock';

  @override
  void initState() {
    super.initState();
    _triggerBiometrics();
  }

  Future<void> _triggerBiometrics() async {
    if (_isAuthenticating) return;
    setState(() => _isAuthenticating = true);
    
    try {
      bool authenticated = await auth.authenticate(
        localizedReason: 'Scan your fingerprint to continue',
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: true),
      );

      if (authenticated) {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool('show_lock_screen', false);
        
        String? lockedApp = prefs.getString('currently_locking_app');
        
        // FEATURE 1: Add the app to the "unlocked session" list
        if (lockedApp != null) {
          List<String> session = prefs.getStringList('unlocked_session') ?? [];
          if (!session.contains(lockedApp)) {
            session.add(lockedApp);
            await prefs.setStringList('unlocked_session', session);
          }
        }

        // LOCKOUT LOOP FIX
        if (lockedApp == myPackageName) {
          // We are unlocking the App Locker itself. Just dismiss the lock screen overlay!
          if (mounted) Navigator.of(context).pop();
        } else {
          // 3. FIX THE SUICIDE COMMAND: Hide the app instead of killing it!
          await platform.invokeMethod('sendToBackground');
        }
      } else {
        _kickToHomeScreen();
      }
    } catch (e) {
      _kickToHomeScreen();
    } finally {
      if (mounted) setState(() => _isAuthenticating = false);
    }
  }

  Future<void> _kickToHomeScreen() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_lock_screen', false);
    
    const AndroidIntent intent = AndroidIntent(
      action: 'android.intent.action.MAIN',
      category: 'android.intent.category.HOME',
      flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
    );
    await intent.launch();
    
    // 4. FIX THE SUICIDE COMMAND HERE TOO
    await platform.invokeMethod('sendToBackground');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, 
      onPopInvoked: (didPop) async {
        if (!didPop) await _kickToHomeScreen();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF121212),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_outline, size: 100, color: Colors.blueAccent),
              const SizedBox(height: 30),
              const Text("App Locked", style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text("Authentication required to access", style: TextStyle(color: Colors.grey, fontSize: 16)),
              const SizedBox(height: 60),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))
                ),
                icon: const Icon(Icons.fingerprint, size: 28),
                label: const Text("Verify Identity", style: TextStyle(fontSize: 18)),
                onPressed: _triggerBiometrics,
              )
            ],
          ),
        ),
      ),
    );
  }
}