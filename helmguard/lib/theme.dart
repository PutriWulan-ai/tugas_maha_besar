import 'package:flutter/material.dart';

/// Palet warna diambil dari desain Figma (tema gelap + aksen biru).
class C {
  static const bg = Color(0xFF000000);
  static const navBg = Color(0xFF121214);
  static const card = Color(0xFF1C1D21);
  static const cardBorder = Color(0xFF2E3036);
  static const navy = Color(0xFF10253F);
  static const navyChip = Color(0xFF14365C);
  static const blue = Color(0xFF007AFF);
  static const blueSoft = Color(0xFF5AA9FF);
  static const blueMuted = Color(0xFF3E6A99);
  static const slate = Color(0xFF6F7F94);
  static const red = Color(0xFFFF453A);
  static const redBg = Color.fromARGB(255, 9, 3, 3);
  static const redBorder = Color(0xFFB02A2A);
  static const green = Color(0xFF2E7D32);
  static const greenBorder = Color(0xFF3FA044);
  static const greenLight = Color(0xFF30D158);
  static const timeline = Color(0xFF30314D);
  static const timelineBorder = Color(0xFF4A4C6A);
  static const textDim = Color(0xFF9AA0AA);

  static const dim = TextStyle(color: textDim, fontSize: 14);
}

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(
      primary: C.blue,
      surface: C.card,
      onSurface: Colors.white,
      error: C.red,
    ),
    textTheme: base.textTheme.apply(bodyColor: Colors.white, displayColor: Colors.white),
    appBarTheme: const AppBarTheme(
      backgroundColor: C.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: Colors.white,
    ),
    dividerColor: C.cardBorder,
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: C.navy,
      contentTextStyle: TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
