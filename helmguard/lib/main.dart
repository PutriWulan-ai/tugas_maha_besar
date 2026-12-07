import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_config.dart';
import 'data/backend.dart';
import 'data/mock_backend.dart';
import 'data/supabase_backend.dart';
import 'firebase_options.dart';
import 'l10n.dart';
import 'screens/splash_screen.dart';
import 'services/alarm_service.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Muat mode & bahasa tersimpan sebelum layar pertama digambar (tanpa kedip).
  try {
    final prefs = await SharedPreferences.getInstance();
    C.dark = prefs.getBool('hg_dark') ?? true;
    L.english = prefs.getString('hg_language') == 'English';
  } catch (e) {
    debugPrint('Gagal membaca tema/bahasa: $e');
  }
  applySystemUi();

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

  bool _dark = C.dark;
  bool _english = L.english;

  @override
  void initState() {
    super.initState();
    _state.addListener(_onState);
  }

  /// Saat mode gelap/terang atau bahasa berganti: warna & teks dibaca dari variabel global
  /// (C.dark, L.english), jadi seluruh widget perlu digambar ulang (state & navigasi tetap).
  void _onState() {
    if (_dark == C.dark && _english == L.english) return;
    _dark = C.dark;
    _english = L.english;
    applySystemUi();
    setState(() {});
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  void dispose() {
    _state.removeListener(_onState);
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
