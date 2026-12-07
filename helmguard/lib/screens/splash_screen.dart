import 'package:flutter/material.dart' hide Text;

import '../theme.dart';
import 'auth_gate.dart';
import '../l10n.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const AuthGate(),
          transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.2),
            radius: 0.9,
            colors: [C.heroTop, C.bg],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 5),
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: C.navy,
                  shape: BoxShape.circle,
                  border: Border.all(color: C.blue.withOpacity(0.5), width: 2),
                  boxShadow: [BoxShadow(color: C.blue.withOpacity(0.35), blurRadius: 40)],
                ),
                child: Icon(Icons.verified_user_outlined, size: 64, color: C.blueSoft),
              ),
              const SizedBox(height: 28),
              const Text('HelmGuard', style: TextStyle(fontSize: 38, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
              const SizedBox(height: 12),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 48),
                child: Text(
                  'Pelacakan helm pintar dengan GPS untuk keamanan berkendara yang lebih terjamin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.textDim, fontSize: 15, height: 1.4),
                ),
              ),
              const Spacer(flex: 6),
              Text('HelmGuard • GPS & Keamanan Helm', style: TextStyle(color: C.textDim, fontSize: 12.5)),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
