import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../core/app_config.dart';
import '../theme.dart';

/// Filter warna agar tile OSM standar (terang) tampil gelap sesuai desain aplikasi.
/// Nonaktifkan lewat AppConfig.darkMapFilter = false untuk tampilan asli openstreetmap.org.
const ColorFilter _darkMatrix = ColorFilter.matrix(<double>[
  -0.14882, -0.50064, -0.05054, 0, 192.5,
  -0.18071, -0.60792, -0.06137, 0, 242.75,
  -0.21260, -0.71520, -0.07220, 0, 301,
  0, 0, 0, 1, 0,
]);

/// Layer tile dari server resmi OpenStreetMap (https://tile.openstreetmap.org).
TileLayer osmTileLayer() => TileLayer(
      urlTemplate: AppConfig.tileUrl,
      userAgentPackageName: AppConfig.userAgent,
      maxNativeZoom: 19,
       tileBuilder: (AppConfig.darkMapFilter && C.dark)
          ? (context, tilesContainer, tiles) =>
              ColorFiltered(colorFilter: _darkMatrix, child: tilesContainer)
          : null,
    );
