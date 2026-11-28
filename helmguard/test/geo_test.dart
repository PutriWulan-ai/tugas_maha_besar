import 'package:flutter_test/flutter_test.dart';
import 'package:helmguard/core/geo.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('shiftMeters menggeser titik sesuai jarak', () {
    const a = LatLng(-7.7478, 110.3620);
    final b = shiftMeters(a, east: 100);
    expect(distanceBetween(a, b), closeTo(100, 1));
  });

  test('fmtMeters', () {
    expect(fmtMeters(42.4), '42 m');
    expect(fmtMeters(1500), '1.5 km');
  });
}
