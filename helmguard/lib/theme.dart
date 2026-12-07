import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Palet warna aplikasi. Nilainya mengikuti mode gelap/terang lewat [C.dark]
/// (diatur oleh AppState; semua layar dibangun ulang saat mode berganti).
class C {
  /// true = mode gelap (desain Figma asli), false = mode terang.
  static bool dark = true;

  static Color _p(int d, int l) => Color(dark ? d : l);

  static Color get bg => _p(0xFF000000, 0xFFF2F4F8);
  static Color get navBg => _p(0xFF121214, 0xFFFFFFFF);
  static Color get card => _p(0xFF1C1D21, 0xFFFFFFFF);
  static Color get cardBorder => _p(0xFF2E3036, 0xFFDDE1E8);
  static Color get navy => _p(0xFF10253F, 0xFFE6F0FC);
  static Color get navyChip => _p(0xFF14365C, 0xFFD6E7FA);
  static const blue = Color(0xFF007AFF);
  static Color get blueSoft => _p(0xFF5AA9FF, 0xFF2B7DE9);
  static Color get blueMuted => _p(0xFF3E6A99, 0xFF6F9BCB);
  static Color get slate => _p(0xFF6F7F94, 0xFF7F8CA0);
  static Color get red => _p(0xFFFF453A, 0xFFE5362B);
  static Color get redBg => _p(0xFF4A1414, 0xFFFDE4E2);
  static Color get redBorder => _p(0xFFB02A2A, 0xFFE58A85);
  static Color get green => _p(0xFF2E7D32, 0xFFDFF3E1);
  static Color get greenBorder => _p(0xFF3FA044, 0xFF7CC77F);
  static Color get greenLight => _p(0xFF30D158, 0xFF1E9E48);
  static Color get timeline => _p(0xFF30314D, 0xFFE8E9F5);
  static Color get timelineBorder => _p(0xFF4A4C6A, 0xFFC5C7DE);
  static Color get textDim => _p(0xFF9AA0AA, 0xFF6B7280);

  /// Warna teks utama.
  static Color get text => _p(0xFFFFFFFF, 0xFF111827);

  /// Warna merah untuk tombol/teks bahaya (Hapus, Keluar).
  static Color get danger => _p(0xFFFF6B6B, 0xFFD93A3A);

  /// Bagian atas gradasi layar login/splash.
  static Color get heroTop => _p(0xFF0B2342, 0xFFD3E5FB);

  /// Latar peta saat tile belum termuat & ikon "kosong" di Beranda.
  static Color get mapBg => _p(0xFF0E1A2E, 0xFFE3E8EF);
  static Color get emptyIcon => _p(0xFF14294A, 0xFFD3DFEE);

  /// Warna elemen di atas peta (titik, pin, atribusi).
  static Color get mapInk => dark ? Colors.white : const Color(0xFF1B3A66);
  static Color get mapRing => _p(0xFFB0B8C4, 0xFF5C6B82);

  static TextStyle get dim => TextStyle(color: textDim, fontSize: 14);
}

/// Warna status bar & navigation bar sistem mengikuti mode gelap/terang.
void applySystemUi() {
  final icons = C.dark ? Brightness.light : Brightness.dark;
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    systemNavigationBarColor: C.navBg,
    systemNavigationBarIconBrightness: icons,
  ));
}

ThemeData buildTheme() {
  final base = C.dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
  final scheme = C.dark
      ? ColorScheme.dark(primary: C.blue, surface: C.card, onSurface: C.text, error: C.red)
      : ColorScheme.light(primary: C.blue, surface: C.card, onSurface: C.text, error: C.red);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: scheme,
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text),
    appBarTheme: AppBarTheme(
      backgroundColor: C.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: C.text,
    ),
    dividerColor: C.cardBorder,
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.dark ? C.navy : const Color(0xFF1F2937),
      contentTextStyle: const TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
