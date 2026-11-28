import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/app_config.dart';
import '../core/geo.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/osm_tile_layer.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onAddDevice, required this.onSeeAll});

  final VoidCallback onAddDevice;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Column(
      children: [
        const _HomeHeader(),
        Expanded(
          child: s.devices.isEmpty ? const _EmptyState() : _MapAndSheet(onSeeAll: onSeeAll),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- header

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final d = s.selected;
    return Container(
      color: C.bg,
      padding: EdgeInsets.fromLTRB(28, MediaQuery.of(context).padding.top + 16, 28, 18),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  // Tekan lama = menu simulasi (demo)
                  onLongPress: () => showSimulationSheet(context),
                  child: Text('HelmGuard | Halo, ${s.userName}',
                      style: const TextStyle(color: C.textDim, fontSize: 15)),
                ),
              ),
              HgAvatar(s.userInitials, size: 40),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined, color: C.blueSoft, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d?.name ?? 'Helm Kamu',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(d?.serial ?? '------', style: C.dim),
                    ],
                  ),
                ),
                const _DeviceChip(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceChip extends StatelessWidget {
  const _DeviceChip();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final label = s.selected?.shortCode ?? '---';
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: C.navyChip,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.blue.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          const Icon(Icons.keyboard_arrow_down, color: C.blueSoft),
        ],
      ),
    );
    if (s.devices.isEmpty) return chip;
    return PopupMenuButton<String>(
      onSelected: s.selectDevice,
      color: C.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (_) => [
        for (final d in s.devices) PopupMenuItem(value: d.id, child: Text('${d.name} · ${d.serial}')),
      ],
      child: chip,
    );
  }
}

// ---------------------------------------------------------------- empty state

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inventory_2_outlined, size: 200, color: Color(0xFF14294A)),
          const SizedBox(height: 40),
          const Text('No GPS Found!',
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Color(0xFFB8B8B8), letterSpacing: 1)),
          const SizedBox(height: 12),
          const Text("Let's add your GPS first below",
              style: TextStyle(color: Color(0xFFB8B8B8), fontSize: 15, letterSpacing: 1)),
          const SizedBox(height: 120),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- map + sheet

class _MapAndSheet extends StatelessWidget {
  const _MapAndSheet({required this.onSeeAll});
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final d = s.selected!;
    final nav = s.mode == HomeMode.navigating;
    return Stack(
      children: [
        Positioned.fill(
          child: HelmMap(
            // Key tidak memuat posisi live: peta hanya di-fit ulang saat perangkat,
            // titik pusat, radius, atau mode navigasi berubah.
            key: ValueKey('${d.id}|$nav|${d.radiusM}|${d.anchor.latitude}|${d.anchor.longitude}'),
            device: d,
            navigating: nav,
            user: s.userPosition,
          ),
        ),
        DraggableScrollableSheet(
          initialChildSize: 0.46,
          minChildSize: 0.26,
          maxChildSize: 0.9,
          builder: (context, controller) => _Sheet(controller: controller, onSeeAll: onSeeAll),
        ),
      ],
    );
  }
}

/// Peta OpenStreetMap (tile gelap) + lingkaran radius + posisi helm.
class HelmMap extends StatelessWidget {
  const HelmMap({super.key, required this.device, required this.navigating, required this.user});

  final Device device;
  final bool navigating;
  final LatLng user;

  CameraFit _fit() {
    final pts = navigating
        ? <LatLng>[user, device.position, device.anchor]
        : <LatLng>[...circleExtent(device.anchor, device.radiusM), device.position];
    return CameraFit.coordinates(
      coordinates: pts,
      // padding bawah besar agar area terlihat tidak tertutup bottom sheet
      padding: const EdgeInsets.fromLTRB(36, 36, 36, 290),
      maxZoom: 19,
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = device;
    final out = d.outside && d.secured;
    final ring = out ? C.red : const Color(0xFFB0B8C4);

    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCameraFit: _fit(),
            backgroundColor: const Color(0xFF0E1A2E),
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          ),
          children: [
            osmTileLayer(),
            CircleLayer(circles: [
              CircleMarker(
                point: d.anchor,
                radius: d.radiusM,
                useRadiusInMeter: true,
                color: ring.withValues(alpha: 0.18),
                borderColor: ring.withValues(alpha: 0.75),
                borderStrokeWidth: 2,
              ),
            ]),
            if (!navigating && d.trail.length > 1)
              PolylineLayer(polylines: [
                Polyline(points: d.trail, strokeWidth: 3, color: C.blueSoft.withValues(alpha: 0.7)),
              ]),
            // TODO: ganti garis lurus ini dengan rute jalan (mis. OSRM / OpenRouteService).
            if (navigating)
              PolylineLayer(polylines: [
                Polyline(points: [user, d.position], strokeWidth: 6, color: C.blue),
              ]),
            MarkerLayer(markers: [
              // titik pusat radius
              Marker(
                point: d.anchor,
                width: 14,
                height: 14,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.75),
                    shape: BoxShape.circle,
                    border: Border.all(color: C.bg, width: 2),
                  ),
                ),
              ),
              // posisi pengguna (hanya saat navigasi)
              if (navigating)
                Marker(
                  point: user,
                  width: 24,
                  height: 24,
                  child: Container(
                    decoration: BoxDecoration(
                      color: C.blue,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                  ),
                ),
              // posisi helm (live)
              Marker(
                point: d.position,
                width: 48,
                height: 48,
                alignment: Alignment.topCenter,
                child: Icon(Icons.location_on, size: 46, color: out ? C.red : Colors.white),
              ),
            ]),
          ],
        ),
        Positioned(
          top: 6,
          right: 10,
          child: Text(AppConfig.attribution,
              style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.55))),
        ),
      ],
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.controller, required this.onSeeAll});
  final ScrollController controller;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final d = s.selected!;
    final alertMode = s.mode != HomeMode.normal;
    final moves = s.movementsFor(d);

    return Container(
      decoration: const BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: C.cardBorder)),
      ),
      child: ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: C.slate, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 16),
          if (alertMode) _AlertBanner(serial: d.serial) else _StatusButton(on: d.secured, serial: d.serial),
          const SizedBox(height: 14),
          _Metrics(radius: d.radiusM, battery: d.battery, distance: d.distanceM, outside: d.outside),
          if (s.mode == HomeMode.alert) ...[
            const SizedBox(height: 16),
            _ActionButton(label: 'Ikuti', icon: Icons.navigation_outlined, color: C.blue, onTap: s.follow),
            const SizedBox(height: 10),
            _ActionButton(
              label: 'Abaikan',
              icon: Icons.notifications_off_outlined,
              color: C.slate,
              onTap: () async {
                final ok = await showHelmDialog(
                  context,
                  icon: Icons.notifications_off_outlined,
                  message: 'Apakah kamu yakin ingin mengabaikannya?',
                );
                if (ok == true) s.ignoreAlert();
              },
            ),
          ],
          if (s.mode == HomeMode.navigating) ...[
            const SizedBox(height: 16),
            _ActionButton(label: 'Aman', icon: Icons.thumb_up_alt_outlined, color: C.green, onTap: s.markSafe),
            const SizedBox(height: 10),
            _ActionButton(label: 'Keluar Navigasi', icon: Icons.arrow_back, color: C.slate, onTap: s.exitNavigation),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text('Pergerakan 2 Jam terakhir',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
              ),
              GestureDetector(
                onTap: onSeeAll,
                child: const Text('See all', style: TextStyle(color: C.textDim, fontSize: 14)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (moves.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: Text('Belum ada pergerakan.', style: C.dim)),
            ),
          for (final m in moves) _MovementTile(entry: m),
        ],
      ),
    );
  }
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({required this.on, required this.serial});
  final bool on;
  final String serial;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: on ? C.blue : C.slate,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              on ? 'GPS $serial ON' : 'GPS $serial · Alarm OFF',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.serial});
  final String serial;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: C.redBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.redBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: C.red, size: 40),
          const SizedBox(width: 14),
          Expanded(
            child: Text('WARNING: HELM $serial BERADA DI LUAR AREA AMAN',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, height: 1.25)),
          ),
        ],
      ),
    );
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.radius, required this.battery, required this.distance, required this.outside});
  final double radius;
  final int battery;
  final double distance;
  final bool outside;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Radius aman saat ini', style: C.dim),
                    const SizedBox(height: 4),
                    Text(fmtMeters(radius), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              Container(width: 1, color: C.cardBorder, margin: const EdgeInsets.symmetric(horizontal: 14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Status baterai', style: C.dim),
                    const SizedBox(height: 8),
                    Text('$battery%', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.straighten, size: 18, color: outside ? C.red : C.textDim),
            const SizedBox(width: 6),
            Text('Jarak dari titik pusat: ${fmtMeters(distance)}',
                style: TextStyle(color: outside ? C.red : C.textDim, fontSize: 14)),
          ],
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.icon, required this.color, required this.onTap});
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.entry});
  final MovementEntry entry;

  @override
  Widget build(BuildContext context) {
    final (bg, border, icon, iconColor, timeColor) = switch (entry.kind) {
      MoveKind.alert => (C.redBg, C.redBorder, Icons.error_outline, C.red, Colors.white),
      MoveKind.safe => (C.green, C.greenBorder, Icons.error_outline, C.greenLight, Colors.white),
      MoveKind.normal => (C.timeline, C.timelineBorder, Icons.schedule, C.blue, C.blue),
    };
    return Container(
      height: 54,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: entry.kind == MoveKind.alert ? 2 : 1),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 24),
          const SizedBox(width: 10),
          Text(entry.time, style: TextStyle(color: timeColor, fontSize: 17)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(entry.place,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- menu simulasi

void showSimulationSheet(BuildContext context) {
  final s = AppScope.of(context);
  final hasDevice = s.selected != null;
  showModalBottomSheet(
    context: context,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                s.isMock ? 'Simulasi (demo)' : 'Simulasi hanya tersedia di mode demo',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          ListTile(
            enabled: s.isMock && hasDevice,
            leading: const Icon(Icons.warning_amber_rounded, color: C.red),
            title: const Text('Helm keluar dari radius'),
            subtitle: const Text('Alarm hanya berbunyi jika Mode Aman aktif'),
            onTap: () {
              Navigator.pop(ctx);
              s.simulateLeave();
            },
          ),
          ListTile(
            enabled: s.isMock && hasDevice,
            leading: const Icon(Icons.undo, color: C.greenLight),
            title: const Text('Helm kembali ke dalam radius'),
            onTap: () {
              Navigator.pop(ctx);
              s.simulateReturn();
            },
          ),
          ListTile(
            enabled: s.isMock,
            leading: const Icon(Icons.inventory_2_outlined, color: C.textDim),
            title: const Text('Kosongkan perangkat (empty state)'),
            onTap: () {
              Navigator.pop(ctx);
              s.clearDevices();
            },
          ),
          ListTile(
            enabled: s.isMock,
            leading: const Icon(Icons.restart_alt, color: C.textDim),
            title: const Text('Reset data demo'),
            onTap: () {
              Navigator.pop(ctx);
              s.reset();
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
