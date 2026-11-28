import 'package:flutter/material.dart';

import '../core/geo.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key, required this.onAddDevice});
  final VoidCallback onAddDevice;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final allSecured = s.devices.isNotEmpty && s.securedCount == s.devices.length;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('HelmGuard · Halo, ${s.userName}', style: C.dim),
                    const SizedBox(height: 4),
                    const Text('Pusat Kendali', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              HgAvatar(s.userInitials, size: 54, showDot: true),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined, color: C.blueSoft, size: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(allSecured ? 'Semua barang terpantau' : 'Ada barang belum terlindungi',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text('${s.devices.length} perangkat online · ${s.securedCount} terlindungi', style: C.dim),
                    ],
                  ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(color: C.blueSoft, shape: BoxShape.circle),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              const Expanded(child: Text('My Devices', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
              TextButton.icon(
                onPressed: onAddDevice,
                icon: const Icon(Icons.add, color: C.blueSoft),
                label: const Text('Tambah', style: TextStyle(color: C.blueSoft, fontSize: 17, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (s.devices.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: Text('Belum ada perangkat. Tekan "Tambah" untuk menghubungkan.', style: C.dim)),
            ),
          for (final d in s.devices) _DeviceCard(device: d),
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.device});
  final Device device;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final low = device.battery <= 20;
    final batteryColor = low ? C.red : C.greenLight;
    final alarmOff = !device.secured;
    final out = device.outside && device.secured;
    final statusText = alarmOff ? 'Alarm nonaktif' : (out ? 'Di luar radius' : 'Aman');
    final statusColor = alarmOff ? C.textDim : (out ? C.red : C.blueSoft);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: out ? C.red : C.blue, width: 1.2),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(14)),
                child: Icon(device.category.icon, color: C.blueSoft, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(device.name, style: const TextStyle(fontSize: 20)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 18, color: C.textDim),
                        const SizedBox(width: 4),
                        Expanded(child: Text(device.location, style: C.dim.copyWith(fontSize: 15), overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.radar, size: 18, color: C.textDim),
                        const SizedBox(width: 4),
                        Text('Radius ${fmtMeters(device.radiusM)} · jarak ${fmtMeters(device.distanceM)}',
                            style: C.dim.copyWith(fontSize: 14)),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _showEditSheet(context, device),
                icon: const Icon(Icons.settings_outlined, color: C.textDim, size: 28),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(statusText, style: TextStyle(color: statusColor, fontSize: 16)),
              const Spacer(),
              Icon(Icons.battery_full, color: batteryColor, size: 22),
              const SizedBox(width: 4),
              Text('${device.battery}%', style: TextStyle(color: batteryColor, fontSize: 16)),
            ],
          ),
          const Divider(height: 28),
          Row(
            children: [
              const Expanded(child: Text('Alarm Radius (Mode Aman)', style: TextStyle(color: C.textDim, fontSize: 16))),
              HgSwitch(value: device.secured, onChanged: (v) => s.setAlarm(device.id, v)),
            ],
          ),
        ],
      ),
    );
  }
}

void _showEditSheet(BuildContext context, Device d) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _EditSheet(device: d),
  );
}

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.device});
  final Device device;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late double _radius = widget.device.radiusM;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final d = widget.device;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 22, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(d.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text('ID hardware: ${d.serial}', style: C.dim),
            const SizedBox(height: 18),
            const Text('Radius aman maksimal', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            RadiusPicker(value: _radius, onChanged: (v) => setState(() => _radius = v)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await showHelmDialog(
                        context,
                        icon: Icons.delete_outline,
                        message: 'Apakah kamu yakin ingin menghapus perangkat ini?',
                      );
                      if (ok == true) {
                        s.removeDevice(d.id);
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.delete_outline, color: Color(0xFFFF6B6B)),
                    label: const Text('Hapus', style: TextStyle(color: Color(0xFFFF6B6B))),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      side: const BorderSide(color: C.cardBorder),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      s.updateRadius(d.id, _radius);
                      Navigator.pop(context);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: C.blue,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Simpan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
