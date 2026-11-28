import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_config.dart';
import 'data/backend.dart';
import 'data/mock_backend.dart';
import 'data/supabase_backend.dart';
import 'firebase_options.dart';
import 'screens/splash_screen.dart';
import 'services/alarm_service.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.navBg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  final alarm = LocalAlarmService();
  await alarm.init();

  // Mode data: simulasi (default) atau Supabase (--dart-define=SUPABASE_ANON_KEY=...).
  Backend backend;
  if (AppConfig.useSupabase) {
    // Push notification (opsional) memakai FCM. Dilewati jika `flutterfire configure` belum dijalankan.
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    } catch (e) {
      debugPrint('Push FCM dinonaktifkan: $e');
    }
    try {
      backend = await SupabaseBackend.create();
    } catch (e) {
      debugPrint('Supabase gagal diinisialisasi ($e). Memakai data simulasi.');
      backend = MockBackend();
    }
  } else {
    backend = MockBackend();
  }

  runApp(HelmGuardApp(backend: backend, alarm: alarm));
}

class HelmGuardApp extends StatefulWidget {
  const HelmGuardApp({super.key, required this.backend, required this.alarm});

  final Backend backend;
  final AlarmService alarm;

  @override
  State<HelmGuardApp> createState() => _HelmGuardAppState();
}

class _HelmGuardAppState extends State<HelmGuardApp> {
  late final AppState _state = AppState(backend: widget.backend, alarm: widget.alarm);

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: MaterialApp(
        title: 'HelmGuard',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const SplashScreen(),
      ),
    );
  }
}
