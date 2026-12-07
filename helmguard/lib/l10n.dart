import 'package:flutter/material.dart' as mat;
import 'package:flutter/widgets.dart' hide Text;

/// Bahasa aplikasi. Teks di kode ditulis dalam bahasa Indonesia; saat [english] true,
/// [tr] menerjemahkannya lewat kamus di bawah. Teks yang tidak ada di kamus tampil apa adanya.
class L {
  static bool english = false;
}

/// Mengganti `Text` bawaan Flutter: otomatis menerjemahkan isinya lewat [tr].
/// Pakai dengan `import 'package:flutter/material.dart' hide Text;` + `import '../l10n.dart';`.
class Text extends StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;

  @override
  Widget build(BuildContext context) => mat.Text(
        tr(data),
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        softWrap: softWrap,
      );
}

/// Menerjemahkan [s] (Indonesia) ke bahasa aktif.
String tr(String s) {
  if (!L.english) return s;
  final exact = _en[s];
  if (exact != null) return exact;
  for (final p in _patterns) {
    final match = p.re.firstMatch(s);
    if (match != null) return p.build(match);
  }
  return s.replaceAllMapped(_monthRe, (mm) => _months[mm[0]!]!);
}

class _Pattern {
  _Pattern(String re, this.build) : re = RegExp(re, dotAll: true);
  final RegExp re;
  final String Function(Match) build;
}

final _monthRe = RegExp(r'\b(Januari|Februari|Maret|April|Mei|Juni|Juli|Agustus|September|Oktober|November|Desember)\b');
const _months = {
  'Januari': 'January',
  'Februari': 'February',
  'Maret': 'March',
  'April': 'April',
  'Mei': 'May',
  'Juni': 'June',
  'Juli': 'July',
  'Agustus': 'August',
  'September': 'September',
  'Oktober': 'October',
  'November': 'November',
  'Desember': 'December',
};

const _periodSummary = {
  'hari ini': 'Today',
  '7 hari terakhir': 'In the last 7 days',
  'sebulan terakhir': 'In the last month',
};

// Urutan penting: pola yang lebih spesifik di atas.
final List<_Pattern> _patterns = [
  _Pattern(r'^Halo, (.*)\. Gunakan sidik jari untuk membuka aplikasi\.$',
      (m) => 'Hello, ${m[1]}. Use your fingerprint to open the app.'),
  _Pattern(r'^(.*?)Halo, (.*)$', (m) => '${m[1]}Hello, ${m[2]}'),
  _Pattern(r'^(\d+) perangkat online · (\d+) terlindungi$', (m) => '${m[1]} devices online · ${m[2]} protected'),
  _Pattern(r'^Radius (.+) · jarak (.+)$', (m) => 'Radius ${m[1]} · distance ${m[2]}'),
  _Pattern(r'^(\d+) aktivitas · (\d+) bahaya$', (m) => '${m[1]} activities · ${m[2]} dangers'),
  _Pattern(r'^Dalam (.+) · (\d+) perangkat$',
      (m) => '${_periodSummary[m[1]] ?? 'In ${m[1]}'} · ${m[2]} devices'),
  _Pattern(r'^Jarak dari titik pusat: (.+)$', (m) => 'Distance from center point: ${m[1]}'),
  _Pattern(r'^WARNING: HELM (.+) BERADA DI LUAR AREA AMAN$', (m) => 'WARNING: HELMET ${m[1]} IS OUTSIDE THE SAFE AREA'),
  _Pattern(r'^ALARM! (.+) keluar dari radius aman$', (m) => 'ALARM! ${m[1]} left the safe radius'),
  _Pattern(r'^Di luar radius · (.+)$', (m) => 'Outside radius · ${m[1]}'),
  _Pattern(r'^Pemantauan dimulai · radius (.+)$', (m) => 'Monitoring started · radius ${m[1]}'),
  _Pattern(r'^ID hardware: (.+)$', (m) => 'Hardware ID: ${m[1]}'),
  _Pattern(r'^PERINGATAN: (.+) keluar area aman!$', (m) => 'WARNING: ${m[1]} left the safe area!'),
  _Pattern(r'^(.+) berada (.+) dari titik pusat \(radius (.+)\)\.$',
      (m) => '${m[1]} is ${m[2]} from the center point (radius ${m[3]}).'),
  _Pattern(r'^Terjadi kesalahan \((.+)\)$', (m) => 'Something went wrong (${m[1]})'),
  _Pattern(r'^Di Perpustakaan (.+)$', (m) => 'At the ${m[1]} Library'),
  _Pattern(r'^Di (.+)$', (m) => 'At ${m[1]}'),
  _Pattern(r'^Parkiran Kampus (\d+) (.+)$', (m) => '${m[2]} Campus Parking Lot ${m[1]}'),
  _Pattern(r'^HelmGuard · Versi (.+)$', (m) => 'HelmGuard · Version ${m[1]}'),
];

const Map<String, String> _en = {
  // navigasi & umum
  'Beranda': 'Home',
  'Perangkat': 'Devices',
  'Riwayat': 'History',
  'Pengaturan': 'Settings',
  'Peringatan': 'Warning',
  'Ya': 'Yes',
  'Batal': 'Cancel',
  'Simpan': 'Save',
  'Hapus': 'Delete',
  'Tambah': 'Add',
  'Matikan': 'Turn off',
  'Ikuti': 'Follow',
  'Abaikan': 'Ignore',
  'Aman': 'Safe',
  'Bahaya': 'Danger',
  'Keluar Navigasi': 'Exit Navigation',
  'Helm': 'Helmet',
  'Helm Kamu': 'Your Helmet',
  'Nama': 'Name',
  'Kata sandi': 'Password',

  // kategori & periode (models)
  'Kendaraan': 'Vehicles',
  'Perlengkapan Kendaraan': 'Vehicle Gear',
  'Perlengkapan': 'Gear',
  'Elektronik': 'Electronics',
  'Tas': 'Bags',
  'Lainnya': 'Others',
  'Hari Ini': 'Today',
  '7 hari terakhir': 'Last 7 days',
  'Sebulan': 'A month',
  'Titik awal pemantauan': 'Monitoring start point',

  // beranda
  'Apakah kamu yakin ingin mengabaikannya?': 'Are you sure you want to ignore it?',
  'Pergerakan 2 Jam terakhir': 'Movement in the last 2 hours',
  'Belum ada pergerakan.': 'No movement yet.',
  'Radius aman saat ini': 'Current safe radius',
  'Status baterai': 'Battery status',
  'Simulasi (demo)': 'Simulation (demo)',
  'Simulasi hanya tersedia di mode demo': 'Simulation is only available in demo mode',
  'Helm keluar dari radius': 'Helmet leaves the radius',
  'Alarm hanya berbunyi jika Mode Aman aktif': 'The alarm only sounds if Safe Mode is on',
  'Helm kembali ke dalam radius': 'Helmet returns inside the radius',
  'Kosongkan perangkat (empty state)': 'Clear devices (empty state)',
  'Reset data demo': 'Reset demo data',
  'Apakah kamu yakin ingin menonaktifkan alarm?': 'Are you sure you want to turn off the alarm?',

  // perangkat
  'Pusat Kendali': 'Control Center',
  'Semua barang terpantau': 'All items are monitored',
  'Ada barang belum terlindungi': 'Some items are unprotected',
  'Belum ada perangkat. Tekan "Tambah" untuk menghubungkan.': 'No devices yet. Tap "Add" to connect one.',
  'Alarm nonaktif': 'Alarm off',
  'Di luar radius': 'Outside radius',
  'Alarm Radius (Mode Aman)': 'Radius Alarm (Safe Mode)',
  'Apakah kamu yakin ingin menghapus perangkat ini?': 'Are you sure you want to delete this device?',
  'Radius aman maksimal': 'Maximum safe radius',

  // riwayat
  'Semua Perangkat': 'All Devices',
  'Semua perangkat': 'All devices',
  'Tidak ada aktivitas pada filter ini.': 'No activity for this filter.',
  'Cari Nama Perangkat': 'Search Device Name',

  // hubungkan perangkat
  'Masukkan ID / serial number perangkat': 'Enter the device ID / serial number',
  'Masukkan kode klaim yang tertera pada stiker perangkat': 'Enter the claim code printed on the device sticker',
  'Perangkat ini sudah terdaftar': 'This device is already registered',
  'Gagal menghubungi server. Periksa koneksi internet.': 'Could not reach the server. Check your internet connection.',
  'Perangkat tidak ditemukan atau GPS belum terdeteksi. Periksa ID/kode klaim dan pastikan perangkat menyala di tempat terbuka.':
      'Device not found or GPS not detected yet. Check the ID/claim code and make sure the device is on and outdoors.',
  'Gagal menyimpan. Periksa koneksi internet.': 'Failed to save. Check your internet connection.',
  'Masukkan ID perangkat': 'Enter device ID',
  'Mencari sinyal GPS...': 'Searching for GPS signal...',
  'GPS terdeteksi': 'GPS detected',
  'Hubungkan Perangkat': 'Connect Device',
  'Masukkan ID / Serial Number Hardware': 'Enter Hardware ID / Serial Number',
  'Pemindai QR belum dihubungkan': 'QR scanner is not connected yet',
  'Temukan ID pada label hardware HelmGuard.': 'Find the ID on the HelmGuard hardware label.',
  'Kode Klaim': 'Claim Code',
  'Contoh: K7Q2-9XMA': 'Example: K7Q2-9XMA',
  'Kode 8 karakter pada stiker / kemasan perangkat. Mencegah orang lain melacak perangkatmu.':
      '8-character code on the device sticker / packaging. Prevents others from tracking your device.',
  'Nama Barang': 'Item Name',
  'Contoh: Helm KYT': 'Example: KYT Helmet',
  'Kategori Barang': 'Item Category',
  'Mencari GPS...': 'Searching GPS...',
  'Cari Perangkat': 'Find Device',
  'Koneksi terenkripsi · Hanya Anda yang punya akses': 'Encrypted connection · Only you have access',
  'GPS terdeteksi & terhubung': 'GPS detected & connected',
  'Tentukan Radius Aman Maksimal': 'Set Maximum Safe Radius',
  'Titik pusat radius adalah lokasi helm saat ini. Jika helm keluar dari radius, alarm & notifikasi akan berbunyi di HP kamu.':
      "The radius center is the helmet's current location. If the helmet leaves the radius, an alarm & notification will sound on your phone.",
  'Menyimpan...': 'Saving...',
  'Mulai Pantau': 'Start Monitoring',

  // login
  'Terjadi kesalahan. Periksa koneksi internet.': 'Something went wrong. Check your internet connection.',
  'Buat akun baru': 'Create a new account',
  'Masuk untuk memantau helm kamu': 'Sign in to monitor your helmet',
  'Daftar': 'Sign up',
  'Masuk': 'Sign in',
  'Sudah punya akun? Masuk': 'Already have an account? Sign in',
  'Belum punya akun? Daftar': "Don't have an account? Sign up",
  'Isi email dan kata sandi': 'Enter your email and password',
  'Lengkapi data (kata sandi minimal 6 karakter)': 'Complete the form (password at least 6 characters)',
  'Email atau kata sandi salah': 'Incorrect email or password',
  'Email belum dikonfirmasi. Cek kotak masuk kamu.': 'Email not confirmed. Check your inbox.',
  'Email sudah terdaftar': 'Email is already registered',
  'Terlalu banyak percobaan, coba lagi nanti': 'Too many attempts, try again later',
  'Kata sandi terlalu lemah (minimal 6 karakter)': 'Password is too weak (at least 6 characters)',
  'Format email tidak valid': 'Invalid email format',
  'Pendaftaran berhasil. Cek email untuk konfirmasi, lalu masuk.': 'Sign-up successful. Check your email to confirm, then sign in.',

  // splash & kunci
  'Pelacakan helm pintar dengan GPS untuk keamanan berkendara yang lebih terjamin.':
      'Smart helmet tracking with GPS for safer riding.',
  'HelmGuard • GPS & Keamanan Helm': 'HelmGuard • GPS & Helmet Security',
  'HelmGuard terkunci': 'HelmGuard is locked',
  'Verifikasi gagal atau dibatalkan. Coba lagi.': 'Verification failed or was cancelled. Try again.',
  'Buka dengan sidik jari': 'Unlock with fingerprint',
  'Keluar & masuk dengan akun lain': 'Sign out & use another account',

  // data demo / aktivitas
  'Kembali ke dalam radius': 'Back inside the radius',
  'Dikonfirmasi aman · titik pusat baru': 'Confirmed safe · new center point',
  'Perangkat terhubung': 'Device connected',
  'Perangkat tidak ditemukan': 'Device not found',

  // pengaturan
  'Profil diperbarui': 'Profile updated',
  'Keluar dari Aplikasi': 'Sign Out of the App',
  'Lu Yakin Mau keluar dari Aplikasi Sekeren ini?': 'Are you sure you want to leave this awesome app?',
  'YA': 'YES',
  'TIDAK': 'NO',
  'NOTIFIKASI': 'NOTIFICATIONS',
  'Peringatan perangkat': 'Device alerts',
  'Alarm & notifikasi saat helm keluar radius': 'Alarm & notification when the helmet leaves the radius',
  'Suara & getaran': 'Sound & vibration',
  'Aktif untuk peringatan penting': 'On for important alerts',
  'KEAMANAN': 'SECURITY',
  'Kunci biometrik': 'Biometric lock',
  'Minta sidik jari setiap aplikasi dibuka': 'Ask for a fingerprint every time the app opens',
  'Hanya tersedia di aplikasi HP': 'Only available in the phone app',
  'Kunci biometrik aktif': 'Biometric lock on',
  'Kunci biometrik dimatikan': 'Biometric lock off',
  'PREFERENSI APLIKASI': 'APP PREFERENCES',
  'Mode Gelap': 'Dark Mode',
  'Bahasa': 'Language',
  'BANTUAN': 'HELP',
  'Pusat bantuan': 'Help center',
  'Panduan perangkat & hubungi kami': 'Device guides & contact us',
  'Keluar Aplikasi': 'Sign Out',
  'Suara & getaran alarm': 'Alarm sound & vibration',
  'Sirine alarm': 'Alarm siren',
  'Getar': 'Vibrate',
  'Segera hadir': 'Coming soon',
  'Perlindungan aktif': 'Protection active',
  'Belum ada yang dijaga': 'Nothing protected yet',
  'Edit profil': 'Edit profile',
  'Dijaga': 'Protected',
  'Aktivitas': 'Activity',
  'Nama tampilan': 'Display name',

  // biometrik (state)
  'Kunci biometrik hanya tersedia di aplikasi HP (Android/iOS)':
      'Biometric lock is only available in the phone app (Android/iOS)',
  'Aktifkan dulu sidik jari atau kunci layar di pengaturan HP':
      'Set up a fingerprint or screen lock in your phone settings first',
  'Verifikasi untuk mengaktifkan kunci biometrik': 'Verify to enable the biometric lock',
  'Verifikasi untuk mematikan kunci biometrik': 'Verify to disable the biometric lock',
  'Verifikasi dibatalkan': 'Verification cancelled',
  'Buka HelmGuard dengan sidik jari': 'Unlock HelmGuard with your fingerprint',
};
