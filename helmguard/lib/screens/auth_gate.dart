import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'login_screen.dart';
import 'main_shell.dart';

/// Memilih layar berdasarkan status login (otomatis berganti saat login / logout).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    if (!s.authReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return s.signedIn ? const MainShell() : const LoginScreen();
  }
}
