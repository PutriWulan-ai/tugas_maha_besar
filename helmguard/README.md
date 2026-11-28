# HelmGuard (Flutter) — pelacakan GPS langsung + alarm radius

Aplikasi HP yang melacak hardware GPS helm lewat ID perangkat (tanpa Bluetooth).
Pengguna memasukkan ID hardware, aplikasi mendeteksi lokasinya, lalu pengguna menentukan
**radius maksimal (meter)**. Jika helm keluar dari radius → alarm + notifikasi berbunyi di HP.
Jika alarm dinonaktifkan → tidak terjadi apa-apa.

## Menjalankan
```bash
flutter create --org com.helmguard --project-name helmguard .
# timpa pubspec.yaml, lib/, assets/ dengan isi zip ini
flutter pub get
flutter run
```

### Setup Android (wajib untuk notifikasi & peta)
`android/app/src/main/AndroidManifest.xml` (di atas `<application>`):
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.VIBRATE"/>
```
`android/app/build.gradle.kts` (dibutuhkan flutter_local_notifications):
```kotlin
android {
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

## Alur pemakaian
1. **Perangkat → Tambah** (atau tombol **+** di Beranda saat kosong).
2. Isi ID hardware (+ nama & kategori) → **Cari Perangkat**. (Demo: ID apa pun valid; `NOTFOUND` = tidak ditemukan.)
3. GPS terdeteksi → atur **radius** (10–500 m, pratinjau di peta) → **Mulai Pantau**.
4. Titik pusat radius = lokasi helm saat pemantauan dimulai.
5. Helm keluar radius → sirine + getar + notifikasi. Pilih **Ikuti**, **Abaikan**, atau **Aman**
   (Aman = helm sudah ditemukan, titik pusat dipindah ke lokasi helm saat ini).
6. Tombol bulat tengah Beranda (atau toggle di tab Perangkat) = alarm ON/OFF.

## Mode demo
Tekan lama teks "HelmGuard | Halo, Kemal" di Beranda: simulasi helm keluar/kembali radius,
kosongkan perangkat, reset data.

## Arsitektur (siap ke backend)
```
UI (screens/)  ──>  AppState  ──>  TrackingRepository (interface)
                        │              ├─ MockTrackingRepository   (dipakai sekarang)
                        │              └─ ApiTrackingRepository    (kerangka backend)
                        └──>  AlarmService (interface) ─ LocalAlarmService
```
- `lib/data/tracking_repository.dart` — kontrak: `lookup(id)` & `watch(id)`.
- `lib/data/api_tracking_repository.dart` — kerangka + kontrak endpoint/WebSocket.
- Ganti satu baris di `main.dart` untuk pindah dari mock ke backend; layar tidak berubah.
- Logika radius/alarm ada di `AppState._evaluate` (nanti bisa dipindah ke server + push FCM
  agar alarm tetap berbunyi saat aplikasi tertutup).

## Struktur
- `lib/core/` konfigurasi (`app_config.dart`: tile OSM, batas radius) & util geo
- `lib/data/` repository lokasi (mock & kerangka API)
- `lib/services/alarm_service.dart` sirine + getar + notifikasi
- `lib/state/app_state.dart` state & logika
- `lib/screens/`, `lib/widgets/` tampilan (desain tidak berubah)
- `assets/sounds/alarm.wav` suara alarm

## Catatan
- Peta: flutter_map + tile resmi OpenStreetMap (tile.openstreetmap.org, © OpenStreetMap contributors).
  Tile OSM berwarna terang; filter gelap diatur lewat `AppConfig.darkMapFilter`.
  Server tile publik OSM tidak untuk trafik besar - saat rilis ganti `AppConfig.tileUrl` ke penyedia/server sendiri.
- Selama simulasi, alarm hanya berbunyi saat aplikasi berjalan. Alarm di latar belakang butuh backend + push notification.


---
## Fase 1: Backend Supabase (sudah tersedia)
Aplikasi punya dua mode data:
- **Simulasi (default)** — `flutter run` — tanpa internet/akun, geofence disimulasikan lokal.
- **Supabase** — `flutter run --dart-define=SUPABASE_ANON_KEY=<anon/publishable key>`
  (URL proyek sudah diisi di `lib/core/app_config.dart`; kunci service_role JANGAN dipakai di aplikasi).

Panduan lengkap (setup, deploy, data, API, keamanan, push FCM) ada di **`supabase/README.md`**; spesifikasi untuk
firmware (interval 1-10 menit, payload) di **`supabase/HARDWARE_PROTOCOL.md`**.

Alur di aplikasi: login/daftar → Perangkat → Tambah → **ID hardware + kode klaim** → GPS terdeteksi →
atur radius → Mulai Pantau. Geofence dihitung server; alarm lokal berbunyi saat status berubah, push FCM saat
aplikasi tertutup. Riwayat & "Pergerakan 2 jam" berisi snapshot **per 30 menit** + kejadian alarm.
