import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

/// Pembungkus `local_auth` untuk kunci biometrik.
/// Di web selalu dianggap tidak tersedia (browser tidak didukung `local_auth`).
class BiometricService {
  final LocalAuthentication _auth = LocalAuthentication();

  /// true jika HP punya sidik jari / wajah / kunci layar yang bisa dipakai.
  Future<bool> isAvailable() async {
    if (kIsWeb) return false;
    try {
      return await _auth.isDeviceSupported();
    } catch (e) {
      debugPrint('Biometrik tidak tersedia: $e');
      return false;
    }
  }

  /// Menampilkan dialog sidik jari bawaan sistem. PIN/pola HP boleh dipakai sebagai cadangan.
  Future<bool> authenticate(String reason) async {
    if (kIsWeb) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(stickyAuth: true),
      );
    } catch (e) {
      debugPrint('Autentikasi biometrik gagal: $e');
      return false;
    }
  }
}
