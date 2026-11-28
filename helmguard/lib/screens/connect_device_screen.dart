import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../data/backend.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/radius_map.dart';

enum _Step { input, searching, found }

/// Menghubungkan aplikasi ke hardware GPS lewat ID (tanpa Bluetooth),
/// lalu menentukan radius aman maksimal.
class ConnectDeviceScreen extends StatefulWidget {
  const ConnectDeviceScreen({super.key});

  @override
  State<ConnectDeviceScreen> createState() => _ConnectDeviceScreenState();
}

class _ConnectDeviceScreenState extends State<ConnectDeviceScreen> {
  final _serial = TextEditingController();
  final _name = TextEditingController();
  final _claim = TextEditingController();
  bool _busy = false;
  DeviceCategory _category = DeviceCategory.perlengkapanKendaraan;
  _Step _step = _Step.input;
  TrackingFix? _fix;
  String? _error;
  double _radius = AppConfig.defaultRadiusM;

  @override
  void dispose() {
    _serial.dispose();
    _name.dispose();
    _claim.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final s = AppScope.of(context);
    final id = _serial.text.trim().toUpperCase();
    if (id.isEmpty) {
      setState(() => _error = 'Masukkan ID / serial number perangkat');
      return;
    }
    if (s.requiresClaimCode && _claim.text.trim().isEmpty) {
      setState(() => _error = 'Masukkan kode klaim yang tertera pada stiker perangkat');
      return;
    }
    if (s.hasSerial(id)) {
      setState(() => _error = 'Perangkat ini sudah terdaftar');
      return;
    }
    setState(() {
      _step = _Step.searching;
      _error = null;
    });
    TrackingFix? fix;
    String? err;
    try {
      fix = await s.findHardware(id, claimCode: _claim.text);
    } on BackendException catch (e) {
      err = e.message;
    } catch (_) {
      err = 'Gagal menghubungi server. Periksa koneksi internet.';
    }
    if (!mounted) return;
    setState(() {
      _fix = fix;
      _step = fix == null ? _Step.input : _Step.found;
      _error = err ??
          (fix == null
              ? 'Perangkat tidak ditemukan atau GPS belum terdeteksi. Periksa ID/kode klaim dan pastikan perangkat menyala di tempat terbuka.'
              : null);
    });
  }

  Future<void> _start() async {
    if (_fix == null || _busy) return;
    final s = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final serial = _serial.text.trim().toUpperCase();
    final name = _name.text.trim().isEmpty ? 'Helm $serial' : _name.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await s.claimDevice(
        serial: serial,
        claimCode: _claim.text,
        name: name,
        category: _category,
        radiusM: _radius,
      );
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text('Pemantauan dimulai · radius ${_radius.round()} m')),
      );
    } on BackendException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Gagal menyimpan. Periksa koneksi internet.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _statusText => switch (_step) {
        _Step.input => 'Masukkan ID perangkat',
        _Step.searching => 'Mencari sinyal GPS...',
        _Step.found => 'GPS terdeteksi',
      };

  @override
  Widget build(BuildContext context) {
    final found = _step == _Step.found && _fix != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Hubungkan Perangkat', style: TextStyle(fontSize: 17))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          _Illustration(status: _statusText, step: _step),
          const SizedBox(height: 28),
          const _Label('Masukkan ID / Serial Number Hardware'),
          TextField(
            controller: _serial,
            enabled: _step != _Step.searching,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) {
              if (_step == _Step.found) setState(() => _step = _Step.input);
            },
            decoration: _input('HG-134-ESP32').copyWith(
              suffixIcon: IconButton(
                icon: const Icon(Icons.qr_code_scanner, color: C.blueSoft),
                onPressed: () => ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Pemindai QR belum dihubungkan'))),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 20),
            child: Text('Temukan ID pada label hardware HelmGuard.', style: TextStyle(color: C.textDim, fontSize: 13)),
          ),
          if (AppScope.of(context).requiresClaimCode) ...[
            const _Label('Kode Klaim'),
            TextField(
              controller: _claim,
              enabled: _step != _Step.searching,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) {
                if (_step == _Step.found) setState(() => _step = _Step.input);
              },
              decoration: _input('Contoh: K7Q2-9XMA'),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 8, bottom: 20),
              child: Text('Kode 8 karakter pada stiker / kemasan perangkat. Mencegah orang lain melacak perangkatmu.',
                  style: TextStyle(color: C.textDim, fontSize: 13)),
            ),
          ],
          const _Label('Nama Barang'),
          TextField(controller: _name, decoration: _input('Contoh: Helm KYT')),
          const SizedBox(height: 22),
          const _Label('Kategori Barang'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in DeviceCategory.values)
                _CategoryChip(category: c, selected: c == _category, onTap: () => setState(() => _category = c)),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: C.redBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: C.redBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: C.red),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!, style: const TextStyle(fontSize: 14))),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 22),
          if (!found)
            SizedBox(
              height: 56,
              child: FilledButton.icon(
                onPressed: _step == _Step.searching ? null : _search,
                icon: _step == _Step.searching
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.gps_fixed),
                label: Text(_step == _Step.searching ? 'Mencari GPS...' : 'Cari Perangkat',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                style: FilledButton.styleFrom(
                  backgroundColor: C.blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
              ),
            ),
          if (found) ..._foundSection(_fix!),
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: Center(
              child: Text('Koneksi terenkripsi · Hanya Anda yang punya akses',
                  style: TextStyle(color: C.textDim, fontSize: 12.5)),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _foundSection(TrackingFix fix) => [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: C.navy,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: C.greenBorder),
          ),
          child: Row(
            children: [
              const Icon(Icons.gps_fixed, color: C.greenLight, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('GPS terdeteksi & terhubung', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      '${fix.position.latitude.toStringAsFixed(5)}, ${fix.position.longitude.toStringAsFixed(5)}',
                      style: C.dim,
                    ),
                  ],
                ),
              ),
              Text('${fix.battery}%', style: const TextStyle(color: C.greenLight, fontSize: 16)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const _Label('Tentukan Radius Aman Maksimal'),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(height: 210, child: RadiusMap(center: fix.position, radius: _radius)),
        ),
        const SizedBox(height: 6),
        RadiusPicker(value: _radius, onChanged: (v) => setState(() => _radius = v)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16)),
          child: const Row(
            children: [
              Icon(Icons.notifications_active_outlined, color: C.blueSoft, size: 26),
              SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Titik pusat radius adalah lokasi helm saat ini. Jika helm keluar dari radius, alarm & notifikasi akan berbunyi di HP kamu.',
                  style: TextStyle(color: C.textDim, fontSize: 14.5, height: 1.35),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 56,
          child: FilledButton.icon(
            onPressed: _busy ? null : _start,
            icon: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.shield_outlined),
            label: Text(_busy ? 'Menyimpan...' : 'Mulai Pantau',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            style: FilledButton.styleFrom(
              backgroundColor: C.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
        ),
      ];

  InputDecoration _input(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: C.textDim),
        filled: true,
        fillColor: C.card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: C.cardBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: C.cardBorder)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: C.blue)),
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category, required this.selected, required this.onTap});
  final DeviceCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 84,
        height: 84,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: selected ? C.navy : C.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? C.blue : C.cardBorder),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(category.icon, size: 28, color: selected ? C.blueSoft : C.textDim),
            const SizedBox(height: 6),
            Text(category == DeviceCategory.perlengkapanKendaraan ? 'Perlengkapan' : category.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: selected ? C.blueSoft : C.textDim)),
          ],
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.status, required this.step});
  final String status;
  final _Step step;

  @override
  Widget build(BuildContext context) {
    final found = step == _Step.found;
    final dotColor = found ? C.greenLight : (step == _Step.searching ? C.blueSoft : C.textDim);
    return SizedBox(
      height: 230,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 230,
            height: 230,
            decoration: BoxDecoration(shape: BoxShape.circle, color: C.navy.withValues(alpha: 0.55)),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 92,
                height: 170,
                decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: C.textDim, width: 2),
                ),
                child: const Icon(Icons.verified_user_outlined, color: C.blueSoft, size: 40),
              ),
              const SizedBox(width: 12),
              for (var i = 0; i < 5; i++)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: found ? C.greenLight : C.blueMuted, shape: BoxShape.circle),
                ),
              const SizedBox(width: 12),
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: C.navy,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: found ? C.greenLight : C.blue),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.satellite_alt, color: found ? C.greenLight : C.blueMuted, size: 34),
                    const SizedBox(height: 6),
                    const Text('GPS / IoT', style: TextStyle(color: C.textDim, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            bottom: 0,
            child: Row(
              children: [
                Icon(Icons.circle, size: 8, color: dotColor),
                const SizedBox(width: 8),
                Text(status, style: const TextStyle(color: C.textDim, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
