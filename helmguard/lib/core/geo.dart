import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

const Distance _distance = Distance();

/// Jarak dua titik dalam meter.
double distanceBetween(LatLng a, LatLng b) => _distance.as(LengthUnit.Meter, a, b);

/// Menggeser titik ke utara / timur (meter). Cukup akurat untuk jarak pendek.
LatLng shiftMeters(LatLng p, {double north = 0, double east = 0}) {
  const mPerDegLat = 111320.0;
  final mPerDegLng = mPerDegLat * math.cos(p.latitude * math.pi / 180);
  return LatLng(p.latitude + north / mPerDegLat, p.longitude + east / mPerDegLng);
}

String fmtMeters(double m) => m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';

/// Empat titik terluar lingkaran (untuk fit kamera peta).
List<LatLng> circleExtent(LatLng c, double r) => [
      shiftMeters(c, north: r),
      shiftMeters(c, north: -r),
      shiftMeters(c, east: r),
      shiftMeters(c, east: -r),
    ];
