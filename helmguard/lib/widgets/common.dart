import 'package:flutter/material.dart' hide Text;

import '../core/app_config.dart';
import '../theme.dart';
import '../l10n.dart';

/// Bottom navigation 4 tab. [gap] = true menyisakan ruang untuk tombol tengah (Beranda).
class HgBottomBar extends StatelessWidget {
  const HgBottomBar({super.key, required this.index, required this.onTap, required this.gap});

  final int index;
  final ValueChanged<int> onTap;
  final bool gap;

  static const _icons = [
    Icons.verified_user_outlined,
    Icons.layers_outlined,
    Icons.history,
    Icons.settings_outlined,
  ];
  static const _labels = ['Beranda', 'Perangkat', 'Riwayat', 'Pengaturan'];

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[];
    for (var i = 0; i < _icons.length; i++) {
      if (gap && i == 2) tiles.add(const SizedBox(width: 92));
      tiles.add(Expanded(
        child: _BarItem(
          icon: _icons[i],
          label: _labels[i],
          active: i == index,
          onTap: () => onTap(i),
        ),
      ));
    }
    return Container(
      decoration: BoxDecoration(
        color: C.navBg,
        border: Border(top: BorderSide(color: C.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(height: 72, child: Row(children: tiles)),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({required this.icon, required this.label, required this.active, required this.onTap});
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? C.blueSoft : C.textDim;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 28, color: color),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12.5, color: color, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class HgAvatar extends StatelessWidget {
  const HgAvatar(this.initials, {super.key, this.size = 40, this.showDot = false});
  final String initials;
  final double size;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.dark ? const Color(0xFF3A3A3C) : const Color(0xFFD5DBE5), shape: BoxShape.circle),
            child: Text(initials, style: TextStyle(fontSize: size * 0.38, fontWeight: FontWeight.w500)),
          ),
          if (showDot)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: C.greenLight,
                  shape: BoxShape.circle,
                  border: Border.all(color: C.bg, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dialog konfirmasi "Peringatan" (kartu navy, tombol Ya / Batal).
Future<bool?> showHelmDialog(BuildContext context, {required IconData icon, required String message}) {
  return showDialog<bool>(
    context: context,
    barrierColor: const Color(0xCC000000),
    builder: (ctx) => Dialog(
      backgroundColor: C.navy,
      insetPadding: const EdgeInsets.symmetric(horizontal: 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: C.text),
            const SizedBox(height: 16),
            const Text('Peringatan', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: _DialogButton('Ya', C.slate, () => Navigator.pop(ctx, true))),
                const SizedBox(width: 12),
                Expanded(child: _DialogButton('Batal', C.blue, () => Navigator.pop(ctx, false))),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _DialogButton extends StatelessWidget {
  const _DialogButton(this.label, this.color, this.onTap);
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      ),
    );
  }
}

/// Dropdown bergaya kartu (filter Riwayat).
class HgDropdown<T> extends StatelessWidget {
  const HgDropdown({
    super.key,
    required this.icon,
    required this.label,
    required this.items,
    required this.itemLabel,
    required this.onSelected,
  });

  final IconData icon;
  final String label;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      onSelected: onSelected,
      color: C.card,
      offset: const Offset(0, 56),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: C.cardBorder),
      ),
      itemBuilder: (_) => [
        for (final e in items)
          PopupMenuItem<T>(value: e, child: Text(itemLabel(e), style: const TextStyle(fontSize: 15))),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: C.textDim),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
            ),
            Icon(Icons.keyboard_arrow_down, color: C.textDim),
          ],
        ),
      ),
    );
  }
}

/// Switch bergaya desain (thumb putih, track biru / abu).
class HgSwitch extends StatelessWidget {
  const HgSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: value,
      onChanged: onChanged,
      activeColor: Colors.white,
      activeTrackColor: C.blue,
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: C.slate,
    );
  }
}

/// Pemilih radius (meter): tombol -/+ dan slider.
class RadiusPicker extends StatelessWidget {
  const RadiusPicker({super.key, required this.value, required this.onChanged});
  final double value;
  final ValueChanged<double> onChanged;

  static const double _step = 5;

  double _clamp(double v) => v.clamp(AppConfig.minRadiusM, AppConfig.maxRadiusM).toDouble();

  @override
  Widget build(BuildContext context) {
    final divisions = ((AppConfig.maxRadiusM - AppConfig.minRadiusM) / _step).round();
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => onChanged(_clamp(value - _step)),
              icon: Icon(Icons.remove_circle_outline, color: C.blueSoft, size: 30),
            ),
            Expanded(
              child: Center(
                child: Text('${value.round()} m',
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
              ),
            ),
            IconButton(
              onPressed: () => onChanged(_clamp(value + _step)),
              icon: Icon(Icons.add_circle_outline, color: C.blueSoft, size: 30),
            ),
          ],
        ),
        Slider(
          value: _clamp(value),
          min: AppConfig.minRadiusM,
          max: AppConfig.maxRadiusM,
          divisions: divisions,
          onChanged: onChanged,
          activeColor: C.blue,
          inactiveColor: C.slate.withOpacity(0.5),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${AppConfig.minRadiusM.round()} m', style: C.dim.copyWith(fontSize: 12.5)),
              Text('${AppConfig.maxRadiusM.round()} m', style: C.dim.copyWith(fontSize: 12.5)),
            ],
          ),
        ),
      ],
    );
  }
}
