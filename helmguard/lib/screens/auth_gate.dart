import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'lock_screen.dart';
import 'login_screen.dart';
import 'main_shell.dart';

/// Memilih layar berdasarkan status login & kunci biometrik (otomatis berganti saat berubah).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    if (!s.authReady || !s.settingsReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!s.signedIn) return const LoginScreen();
    if (s.needsUnlock) return const LockScreen();
    return const MainShell();
  }
}
