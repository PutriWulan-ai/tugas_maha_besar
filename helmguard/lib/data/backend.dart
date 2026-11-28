import 'package:latlong2/latlong.dart';

import '../models.dart';

class BackendUser {
  const BackendUser({required this.uid, required this.name, required this.email});
  final String uid;
  final String name;
  final String email;
}

/// Kesalahan yang aman ditampilkan langsung ke pengguna.
class BackendException implements Exception {
  const BackendException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Lokasi GPS terakhir sebuah hardware.
class TrackingFix {
  const TrackingFix({
    required this.hardwareId,
    required this.position,
    required this.battery,
    required this.at,
  });
  final String hardwareId;
  final LatLng position;
  final int battery;
  final DateTime at;
}

/// KONTRAK backend. UI & AppState hanya memakai antarmuka ini.
///  - MockBackend     : data simulasi lokal (default)
///  - SupabaseBackend : Supabase Auth + Postgres/Realtime + Edge Functions (+ FCM untuk push)
///
/// Geofence (keluar/masuk radius) dihitung OLEH BACKEND; aplikasi hanya menampilkan
/// status `Device.outside` dan membunyikan alarm saat status berubah.
abstract class Backend {
  // --- akun ---
  Stream<BackendUser?> authChanges();
  Future<void> signIn(String email, String password);
  Future<void> register(String name, String email, String password);
  Future<void> signOut();
  Future<void> updateProfileName(String name);

  // --- data realtime ---
  Stream<List<Device>> watchDevices();

  /// Riwayat: snapshot 30 menit + kejadian alarm (terbaru dulu).
  Stream<List<ActivityLog>> watchActivity();

  // --- perangkat ---
  /// Cari hardware via ID (+ kode klaim). null = tidak ditemukan / GPS belum terdeteksi.
  Future<TrackingFix?> lookup(String hardwareId, {String? claimCode});

  Future<void> claim({
    required String hardwareId,
    String? claimCode,
    required String name,
    required DeviceCategory category,
    required double radiusM,
  });

  Future<void> updateSettings(String id, {double? radiusM, bool? alarmEnabled, String? name});
  Future<void> acknowledge(String id);
  Future<void> confirmSafe(String id);
  Future<void> remove(String id);

  void dispose();
}
