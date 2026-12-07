import 'package:flutter/material.dart' hide Text;

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'connect_device_screen.dart';
import 'devices_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import '../l10n.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _openConnect() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConnectDeviceScreen()));
  }

  /// Tombol tengah: tambah perangkat (jika kosong) atau ON/OFF alarm radius perangkat aktif.
  Future<void> _onPower() async {
    final s = AppScope.of(context);
    final d = s.selected;
    if (d == null) {
      _openConnect();
      return;
    }
    if (d.secured) {
      final ok = await showHelmDialog(
        context,
        icon: Icons.power_settings_new,
        message: 'Apakah kamu yakin ingin menonaktifkan alarm?',
      );
      if (ok == true) s.setAlarm(d.id, false);
    } else {
      s.setAlarm(d.id, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final onHome = _index == 0;
    final d = s.selected;
    final active = d == null || d.secured;
    final fabColor = active ? C.blue : C.blueMuted;

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _index,
            children: [
              HomeScreen(onAddDevice: _openConnect, onSeeAll: () => setState(() => _index = 2)),
              DevicesScreen(onAddDevice: _openConnect),
              const HistoryScreen(),
              const SettingsScreen(),
            ],
          ),
          if (s.ringing) const Positioned(top: 0, left: 0, right: 0, child: _RingingBar()),
        ],
      ),
      bottomNavigationBar: HgBottomBar(
        index: _index,
        gap: onHome,
        onTap: (i) => setState(() => _index = i),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: onHome
          ? Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: fabColor,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: fabColor.withOpacity(0.55), blurRadius: 24)],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _onPower,
                  child: Icon(d == null ? Icons.add : Icons.power_settings_new, size: 38, color: Colors.white),
                ),
              ),
            )
          : null,
    );
  }
}

/// Bar alarm di atas semua tab saat sirine berbunyi, supaya bisa dimatikan dari mana saja.
class _RingingBar extends StatelessWidget {
  const _RingingBar();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final name = s.alertDevice?.name ?? 'Helm';
    return Material(
      color: C.redBg,
      elevation: 8,
      child: Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: C.redBorder, width: 2))),
        padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 8, 8),
        child: Row(
          children: [
            Icon(Icons.notifications_active, color: C.red),
            const SizedBox(width: 10),
            Expanded(
              child: Text('ALARM! $name keluar dari radius aman',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
            TextButton(
              onPressed: s.silenceAlarm,
              child: Text('Matikan', style: TextStyle(color: C.text, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}
