import 'package:latlong2/latlong.dart';

/// Konfigurasi terpusat. Ubah di sini saat pindah ke backend / tile server sendiri.
class AppConfig {
  // --- Peta: server tile resmi OpenStreetMap (https://www.openstreetmap.org) ---
  // Tanpa API key. Kebijakan pemakaian: https://operations.osmfoundation.org/policies/tiles/
  // (wajib atribusi + User-Agent; tidak untuk trafik besar - saat rilis gunakan
  // penyedia/server tile sendiri cukup dengan mengganti tileUrl di bawah).
  static const tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const userAgent = 'com.helmguard.app';
  static const attribution = '© OpenStreetMap contributors';

  /// Tile OSM standar berwarna terang. true = diberi filter gelap agar cocok
  /// dengan desain; false = tampilan asli openstreetmap.org.
  static const darkMapFilter = true;

  // --- Radius aman (meter) ---
  static const minRadiusM = 10.0;
  static const maxRadiusM = 500.0;
  static const defaultRadiusM = 50.0;

  // --- Demo ---
  /// Koordinat PERKIRAAN sekitar kampus UTY, hanya untuk data simulasi.
  static const demoCenter = LatLng(-7.7478, 110.3620);

  // --- Backend (Fase 1: Supabase) ---
  /// URL proyek Supabase (tanpa /rest/v1/).
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://zpvbbbjmwsdnvzqkhokk.supabase.co',
  );

  /// Kunci "anon" / "publishable" proyek (Dashboard > Project Settings > API Keys).
  /// AMAN dipakai di aplikasi karena dilindungi RLS. JANGAN PERNAH memakai kunci service_role di sini.
  /// Jalankan:  flutter run --dart-define=SUPABASE_ANON_KEY=<kunci>
  /// Tanpa kunci ini aplikasi memakai data simulasi (MockBackend).
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const useSupabase = supabaseAnonKey != '';

  /// Riwayat dicatat per 30 menit (sama dengan server).
  static const historyIntervalMin = 30;
}
