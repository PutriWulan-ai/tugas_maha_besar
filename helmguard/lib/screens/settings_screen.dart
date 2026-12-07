import 'package:flutter/material.dart' hide Text;

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../l10n.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _editProfile(BuildContext context, AppState s) async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _EditProfileSheet(name: s.userName, email: s.user?.email ?? ''),
    );
    if (name == null || name.trim().isEmpty || name.trim() == s.userName) return;
    await s.setName(name);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil diperbarui')));
    }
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
          side: BorderSide(color: C.timelineBorder),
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
          _ProfileCard(s: s, onEdit: () => _editProfile(context, s)),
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
              trailing: Icon(Icons.chevron_right, color: C.textDim),
              onTap: () => _soundSheet(context),
            ),
          ]),
          const _Section('KEAMANAN'),
          _Card(children: [
            _Tile(
              icon: Icons.fingerprint,
              title: 'Kunci biometrik',
              subtitle: s.biometricAvailable || !s.settingsReady
                  ? 'Minta sidik jari setiap aplikasi dibuka'
                  : 'Hanya tersedia di aplikasi HP',
              trailing: HgSwitch(
                value: s.biometricOn,
                onChanged: (v) async {
                  final msg = await s.setBiometric(v);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(msg ?? (v ? 'Kunci biometrik aktif' : 'Kunci biometrik dimatikan')),
                  ));
                },
              ),
            ),
          ]),
          const _Section('PREFERENSI APLIKASI'),
          _Card(children: [
            _Tile(
              icon: Icons.dark_mode_outlined,
              title: 'Mode Gelap',
              trailing: HgSwitch(value: s.darkMode, onChanged: s.setDarkMode),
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
                    Icon(Icons.keyboard_arrow_down, color: C.textDim),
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
              trailing: Icon(Icons.chevron_right, color: C.textDim),
              onTap: () => _soon(context),
            ),
          ]),
          const SizedBox(height: 28),
          SizedBox(
            height: 60,
            child: OutlinedButton.icon(
              onPressed: () => _logout(context),
              icon: Icon(Icons.logout, color: C.danger),
              label: Text('Keluar Aplikasi',
                  style: TextStyle(color: C.danger, fontSize: 18, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                backgroundColor: C.card,
                side: BorderSide(color: C.cardBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Center(child: Text('HelmGuard · Versi 1.0.0', style: TextStyle(color: C.textDim, fontSize: 13))),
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
                secondary: Icon(Icons.volume_up_outlined, color: C.blueSoft),
                activeColor: C.blue,
              ),
              SwitchListTile(
                value: s.vibrateOn,
                onChanged: s.setVibrate,
                title: const Text('Getar'),
                secondary: Icon(Icons.vibration, color: C.blueSoft),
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
        child: Text(title, style: TextStyle(color: C.textDim, fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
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

// =============================================================== profil

/// Kartu profil: avatar bercincin, nama + email, dan ringkasan aktivitas akun.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.s, required this.onEdit});
  final AppState s;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final email = s.user?.email ?? '';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: C.cardBorder),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [C.navy, C.card],
              stops: [0, 0.65],
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 12, 18),
                child: Row(
                  children: [
                    _ProfileAvatar(s.userInitials, size: 68),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                          if (email.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: C.dim),
                          ],
                          const SizedBox(height: 8),
                          _Chip(
                            icon: s.securedCount > 0 ? Icons.shield_outlined : Icons.shield_moon_outlined,
                            label: s.securedCount > 0 ? 'Perlindungan aktif' : 'Belum ada yang dijaga',
                            color: s.securedCount > 0 ? C.greenLight : C.textDim,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onEdit,
                      tooltip: 'Edit profil',
                      style: IconButton.styleFrom(backgroundColor: C.navyChip),
                      icon: Icon(Icons.edit_outlined, size: 20, color: C.blueSoft),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      _Stat(value: s.devices.length, label: 'Perangkat'),
                      const VerticalDivider(width: 1),
                      _Stat(value: s.securedCount, label: 'Dijaga'),
                      const VerticalDivider(width: 1),
                      _Stat(value: s.logs.length, label: 'Aktivitas'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar inisial dengan cincin gradasi biru.
class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar(this.initials, {this.size = 68});
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [C.blue, C.blueSoft], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: C.navyChip,
          border: Border.all(color: C.card, width: 2.5),
        ),
        child: Text(initials,
            style: TextStyle(fontSize: size * 0.32, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label, style: C.dim.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

/// Bottom sheet edit profil. Avatar ikut berubah saat nama diketik.
class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({required this.name, required this.email});
  final String name;
  final String email;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final _c = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  InputDecoration _field(String label, IconData icon) => InputDecoration(
        labelText: tr(label),
        prefixIcon: Icon(icon, color: C.blueSoft),
        filled: true,
        fillColor: C.bg,
        counterText: '',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: C.blue),
        ),
      );

  void _save() => Navigator.pop(context, _c.text.trim());

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: C.cardBorder, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Edit profil', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 20),
            Center(
              child: ValueListenableBuilder(
                valueListenable: _c,
                builder: (_, v, __) => _ProfileAvatar(AppState.initialsOf(v.text), size: 88),
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _c,
              autofocus: true,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              decoration: _field('Nama tampilan', Icons.person_outline),
            ),
            if (widget.email.isNotEmpty) ...[
              const SizedBox(height: 12),
              TextFormField(
                initialValue: widget.email,
                enabled: false,
                decoration: _field('Email', Icons.mail_outline),
              ),
            ],
            const SizedBox(height: 24),
            ValueListenableBuilder(
              valueListenable: _c,
              builder: (_, v, __) => FilledButton(
                onPressed: v.text.trim().isEmpty ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: C.blue,
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Simpan', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
