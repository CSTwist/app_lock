import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final LocalAuthentication auth = LocalAuthentication();
  bool _isAuthenticating = false;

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
        options: const AuthenticationOptions(
          stickyAuth: true, 
          biometricOnly: true,
        ),
      );

      if (authenticated) {
        // Unlock Success: Hide lock screen and reveal the app underneath
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool('show_lock_screen', false);
        SystemNavigator.pop(); 
      } else {
        // Auth Failed / Cancelled: Kick user back to the Android Home Screen for security!
        _kickToHomeScreen();
      }
    } catch (e) {
      _kickToHomeScreen();
    } finally {
      setState(() => _isAuthenticating = false);
    }
  }

  // Security Measure: Forces the phone to go to the Home Screen
  Future<void> _kickToHomeScreen() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_lock_screen', false);
    
    const AndroidIntent intent = AndroidIntent(
      action: 'android.intent.action.MAIN',
      category: 'android.intent.category.HOME',
      flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
    );
    await intent.launch();
    SystemNavigator.pop(); // Close our locker app
  }

  @override
  Widget build(BuildContext context) {
    // PopScope prevents the user from swiping back to bypass the lock
    return PopScope(
      canPop: false, 
      onPopInvoked: (didPop) async {
        if (!didPop) {
          await _kickToHomeScreen(); // Kick to home screen if they try to swipe back
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF121212), // Deep pitch black/grey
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