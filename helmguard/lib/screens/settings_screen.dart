import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(BuildContext context, AppState s) async {
    final c = TextEditingController(text: s.userName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Ubah nama'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Simpan')),
        ],
      ),
    );
    c.dispose();
    if (name != null) s.setName(name);
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xB3000000),
      builder: (ctx) => Dialog(
        backgroundColor: C.card,
        insetPadding: const EdgeInsets.symmetric(horizontal: 64),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: C.timelineBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 22, 20, 20),
              child: Column(
                children: [
                  Text('Keluar dari Aplikasi', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                  SizedBox(height: 18),
                  Text('Lu Yakin Mau keluar dari Aplikasi Sekeren ini?',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.35)),
                ],
              ),
            ),
            const Divider(height: 1),
            IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: const RoundedRectangleBorder()),
                      child: const Text('YA', style: TextStyle(color: Color(0xFFE00000), fontSize: 20)),
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: const RoundedRectangleBorder()),
                      child: const Text('TIDAK', style: TextStyle(color: C.blue, fontSize: 20)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await AppScope.of(context).signOut();
      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Text('HelmGuard · Halo, ${s.userName}', style: C.dim),
          const SizedBox(height: 4),
          const Text('Pengaturan', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          _Card(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 31,
                    backgroundColor: const Color(0xFF26282C),
                    child: Text(s.userInitials, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500)),
                  ),
                  const SizedBox(width: 16),
                  Text(s.userName, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                  IconButton(
                    onPressed: () => _editName(context, s),
                    icon: const Icon(Icons.edit_outlined, size: 24),
                  ),
                ],
              ),
            ),
          ]),
          const _Section('NOTIFIKASI'),
          _Card(children: [
            _Tile(
              icon: Icons.notifications_none,
              title: 'Peringatan perangkat',
              subtitle: 'Alarm & notifikasi saat helm keluar radius',
              trailing: HgSwitch(value: s.notifOn, onChanged: s.setNotif),
            ),
            const Divider(height: 1, indent: 66),
            _Tile(
              icon: Icons.volume_up_outlined,
              title: 'Suara & getaran',
              subtitle: 'Aktif untuk peringatan penting',
              trailing: const Icon(Icons.chevron_right, color: C.textDim),
              onTap: () => _soundSheet(context),
            ),
          ]),
          const _Section('KEAMANAN'),
          _Card(children: [
            _Tile(
              icon: Icons.fingerprint,
              title: 'Kunci biometrik',
              subtitle: 'Lindungi akses dengan sidik jari',
              trailing: HgSwitch(value: s.biometricOn, onChanged: s.setBiometric),
            ),
          ]),
          const _Section('PREFERENSI APLIKASI'),
          _Card(children: [
            _Tile(
              icon: Icons.dark_mode_outlined,
              title: 'Mode Gelap',
              trailing: HgSwitch(
                value: true,
                onChanged: (_) => ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Mode terang belum tersedia'))),
              ),
            ),
            const Divider(height: 1, indent: 66),
            _Tile(
              icon: Icons.translate,
              title: 'Bahasa',
              trailing: PopupMenuButton<String>(
                onSelected: s.setLanguage,
                color: C.card,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'Indonesia', child: Text('Indonesia')),
                  PopupMenuItem(value: 'English', child: Text('English')),
                ],
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(s.language, style: C.dim.copyWith(fontSize: 16)),
                    const SizedBox(width: 6),
                    const Icon(Icons.keyboard_arrow_down, color: C.textDim),
                  ],
                ),
              ),
            ),
          ]),
          const _Section('BANTUAN'),
          _Card(children: [
            _Tile(
              icon: Icons.help_outline,
              title: 'Pusat bantuan',
              subtitle: 'Panduan perangkat & hubungi kami',
              trailing: const Icon(Icons.chevron_right, color: C.textDim),
              onTap: () => _soon(context),
            ),
          ]),
          const SizedBox(height: 28),
          SizedBox(
            height: 60,
            child: OutlinedButton.icon(
              onPressed: () => _logout(context),
              icon: const Icon(Icons.logout, color: Color(0xFFFF6B6B)),
              label: const Text('Keluar Aplikasi',
                  style: TextStyle(color: Color(0xFFFF6B6B), fontSize: 18, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                backgroundColor: C.card,
                side: const BorderSide(color: C.cardBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Center(child: Text('HelmGuard · Versi 1.0.0', style: TextStyle(color: C.textDim, fontSize: 13))),
        ],
      ),
    );
  }

  void _soundSheet(BuildContext context) {
    final s = AppScope.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (_, __) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Suara & getaran alarm', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
              ),
              SwitchListTile(
                value: s.soundOn,
                onChanged: s.setSound,
                title: const Text('Sirine alarm'),
                secondary: const Icon(Icons.volume_up_outlined, color: C.blueSoft),
                activeColor: C.blue,
              ),
              SwitchListTile(
                value: s.vibrateOn,
                onChanged: s.setVibrate,
                title: const Text('Getar'),
                secondary: const Icon(Icons.vibration, color: C.blueSoft),
                activeColor: C.blue,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _soon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Segera hadir')));
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 0, 10),
        child: Text(title, style: const TextStyle(color: C.textDim, fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(children: children),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, this.subtitle, this.trailing, this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: C.blueSoft, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 18)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: C.dim.copyWith(fontSize: 14)),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
