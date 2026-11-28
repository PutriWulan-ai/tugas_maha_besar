import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/geo.dart';
import '../theme.dart';
import 'osm_tile_layer.dart';

/// Peta kecil (tidak interaktif) untuk pratinjau radius di sekitar [center].
class RadiusMap extends StatelessWidget {
  const RadiusMap({super.key, required this.center, required this.radius});

  final LatLng center;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      key: ValueKey(radius.round()), // fit ulang kamera saat radius berubah
      options: MapOptions(
        initialCameraFit: CameraFit.coordinates(
          coordinates: circleExtent(center, radius),
          padding: const EdgeInsets.all(28),
          maxZoom: 19,
        ),
        backgroundColor: const Color(0xFF0E1A2E),
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
      ),
      children: [
        osmTileLayer(),
        CircleLayer(circles: [
          CircleMarker(
            point: center,
            radius: radius,
            useRadiusInMeter: true,
            color: const Color(0x33B0B8C4),
            borderColor: const Color(0xAAB0B8C4),
            borderStrokeWidth: 2,
          ),
        ]),
        MarkerLayer(markers: [
          Marker(
            point: center,
            width: 44,
            height: 44,
            alignment: Alignment.topCenter,
            child: const Icon(Icons.location_on, size: 42, color: C.blue),
          ),
        ]),
      ],
    );
  }
}
