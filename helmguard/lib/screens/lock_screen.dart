import 'package:flutter/material.dart' hide Text;

import '../state/app_state.dart';
import '../theme.dart';
import '../l10n.dart';

/// Layar kunci: muncul saat aplikasi dibuka jika "Kunci biometrik" aktif.
/// Dialog sidik jari otomatis muncul; jika dibatalkan, pengguna bisa coba lagi atau keluar akun.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final ok = await AppScope.of(context).unlock();
    // Jika berhasil, AuthGate otomatis pindah ke Beranda.
    if (!ok && mounted) {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: C.navy,
                  border: Border.all(color: C.blue.withOpacity(0.5), width: 2),
                ),
                child: Icon(Icons.fingerprint, size: 64, color: C.blueSoft),
              ),
              const SizedBox(height: 28),
              const Text('HelmGuard terkunci', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Text(
                _failed
                    ? 'Verifikasi gagal atau dibatalkan. Coba lagi.'
                    : 'Halo, ${s.userName}. Gunakan sidik jari untuk membuka aplikasi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _failed ? C.red : C.textDim, fontSize: 15, height: 1.4),
              ),
              const Spacer(flex: 4),
              FilledButton.icon(
                onPressed: _busy ? null : _unlock,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Buka dengan sidik jari', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                style: FilledButton.styleFrom(
                  backgroundColor: C.blue,
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : () => s.signOut(),
                child: Text('Keluar & masuk dengan akun lain', style: TextStyle(color: C.textDim)),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
