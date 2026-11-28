import 'dart:async';
import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../core/app_config.dart';
import '../core/geo.dart';
import '../models.dart';
import 'backend.dart';

class _Sim {
  _Sim(this.pos, this.battery) : target = pos;
  LatLng pos;
  LatLng target;
  int battery;
}

/// Backend simulasi (tanpa internet) untuk uji coba UI.
/// Meniru perilaku server: geofence, riwayat per 30 menit, ack, "aman", dsb.
class MockBackend implements Backend {
  MockBackend() {
    _seed();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  final math.Random _rnd = math.Random();
  Timer? _timer;
  BackendUser? _user = const BackendUser(uid: 'demo', name: 'Kemal', email: 'demo@helmguard.app');
  final _authCtl = StreamController<BackendUser?>.broadcast();
  final _devCtl = StreamController<List<Device>>.broadcast();
  final _actCtl = StreamController<List<ActivityLog>>.broadcast();
  final Map<String, _Sim> _sims = {}; // kunci: ID hardware
  final Map<String, int> _bucket = {}; // id perangkat -> bucket snapshot terakhir
  List<Device> _devices = [];
  List<ActivityLog> _logs = [];

  int _currentBucket() =>
      DateTime.now().millisecondsSinceEpoch ~/ (AppConfig.historyIntervalMin * 60 * 1000);

  // ------------------------------------------------------------------ seed

  void _seed() {
    _sims.clear();
    _bucket.clear();
    const c = AppConfig.demoCenter;
    _devices = [
      Device(
        id: 'd1', name: 'Helm Kamu', serial: 'GX561PI',
        category: DeviceCategory.perlengkapanKendaraan,
        anchor: c, radiusM: 50, battery: 8, location: 'Parkiran Kampus 1 UTY',
      ),
      Device(
        id: 'd2', name: 'Helm KYT', serial: 'KY720AB',
        category: DeviceCategory.perlengkapanKendaraan,
        anchor: shiftMeters(c, north: -420, east: 260), radiusM: 30, battery: 85,
        location: 'Di Rumah',
      ),
      Device(
        id: 'd3', name: 'Helm Shoei-X14', serial: 'SH140XQ',
        category: DeviceCategory.perlengkapanKendaraan,
        anchor: shiftMeters(c, north: -430, east: 300), radiusM: 30, battery: 85,
        location: 'Di Rumah', secured: false,
      ),
    ];
    for (final d in _devices) {
      _sims[d.serial] = _Sim(d.anchor, d.battery);
      _bucket[d.id] = _currentBucket();
    }

    final now = DateTime.now();
    ActivityLog snap(Duration ago, String place) => ActivityLog(
          deviceId: 'd1', name: 'Helm Kamu', place: place,
          category: DeviceCategory.perlengkapanKendaraan, at: now.subtract(ago),
        );
    ActivityLog old(int days, int h, int m, String name, String place, DeviceCategory cat,
            {MoveKind kind = MoveKind.normal}) =>
        ActivityLog(
          deviceId: 'old', name: name, place: place, category: cat, kind: kind,
          at: DateTime(now.year, now.month, now.day, h, m).subtract(Duration(days: days)),
        );
    _logs = [
      // 4 snapshot terakhir (tiap 30 menit) untuk "Pergerakan 2 Jam terakhir"
      snap(const Duration(minutes: 30), 'Gold Dragon'),
      snap(const Duration(minutes: 60), 'Parkiran Kampus 1 UTY'),
      snap(const Duration(minutes: 90), 'Parkiran Kampus 1 UTY'),
      snap(const Duration(minutes: 115), 'Parkiran Kampus 1 UTY'),
      old(1, 21, 10, 'My Helm Tercint ahhh', 'UTY', DeviceCategory.perlengkapanKendaraan),
      old(2, 21, 10, 'Playstation 5 - 1', 'Di Rental PS Pixel', DeviceCategory.elektronik),
      old(3, 21, 10, 'My Helm Tercint ahhh', 'UTY', DeviceCategory.perlengkapanKendaraan),
      old(3, 8, 46, 'Helm KYT', 'Di Kaizen', DeviceCategory.perlengkapanKendaraan, kind: MoveKind.alert),
      old(14, 18, 5, 'Honda Vario', 'Di Kos Los Angeles', DeviceCategory.kendaraan),
      old(20, 13, 40, 'Tas Ransel', 'Di Perpustakaan UTY', DeviceCategory.tas),
    ];
  }

  // ------------------------------------------------------------------ simulasi

  void _tick() {
    if (_user == null || _devices.isEmpty) return;
    for (final d in _devices) {
      final s = _sims[d.serial];
      if (s == null) continue;
      final dist = distanceBetween(s.pos, s.target);
      if (dist < 1) {
        s.pos = s.target;
      } else {
        final f = math.min(1.0, math.max(3.0, dist * 0.3) / dist);
        s.pos = LatLng(
          s.pos.latitude + (s.target.latitude - s.pos.latitude) * f,
          s.pos.longitude + (s.target.longitude - s.pos.longitude) * f,
        );
      }
      d.position = shiftMeters(
        s.pos,
        north: (_rnd.nextDouble() - 0.5) * 1.2,
        east: (_rnd.nextDouble() - 0.5) * 1.2,
      );
      d.battery = s.battery;
      d.lastSeen = DateTime.now();
      _evaluate(d, fromFix: true);
    }
    _emitDevices();
  }

  /// Cermin supabase/functions/_shared/geofence.ts (versi sederhana).
  void _evaluate(Device d, {required bool fromFix}) {
    const margin = 3.0;
    final dist = d.distanceM;
    final leaveAt = d.radiusM + margin;
    final returnAt = d.radiusM - math.min(margin, d.radiusM * 0.5);
    final was = d.outside;
    if (!was && dist > leaveAt) {
      d.outside = true;
    } else if (was && dist <= returnAt) {
      d.outside = false;
    }
    if (d.outside && !was) {
      d.acknowledged = false;
      if (d.secured) _log(d, MoveKind.alert, 'Di luar radius · ${fmtMeters(dist)}');
    } else if (!d.outside && was) {
      d.acknowledged = false;
      if (d.secured) _log(d, MoveKind.safe, 'Kembali ke dalam radius');
    }
    if (fromFix) {
      final b = _currentBucket();
      if (_bucket[d.id] != b) {
        _bucket[d.id] = b;
        _log(d, d.outside && d.secured ? MoveKind.alert : MoveKind.normal, d.location);
      }
    }
  }

  void _log(Device d, MoveKind kind, String place) {
    _logs.insert(
      0,
      ActivityLog(
        deviceId: d.id, name: d.name, place: place,
        category: d.category, at: DateTime.now(), kind: kind,
      ),
    );
    if (_logs.length > 400) _logs.removeRange(400, _logs.length);
    if (!_actCtl.isClosed) _actCtl.add(List.of(_logs));
  }

  void _emitDevices() {
    if (!_devCtl.isClosed) _devCtl.add(_devices.map((d) => d.clone()).toList());
  }

  Device? _byId(String id) {
    for (final d in _devices) {
      if (d.id == id) return d;
    }
    return null;
  }

  _Sim? _simFor(String id) {
    final k = id.trim().toUpperCase();
    if (k.isEmpty || k == 'NOTFOUND') return null;
    return _sims.putIfAbsent(k, () {
      final h = k.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7fffffff);
      final north = (h % 160) - 80.0;
      final east = ((h ~/ 160) % 160) - 80.0;
      return _Sim(shiftMeters(AppConfig.demoCenter, north: north, east: east), 40 + h % 60);
    });
  }

  // ---- kontrol demo (dipakai menu simulasi) ----

  void simulateLeave(String deviceId) {
    final d = _byId(deviceId);
    final s = d == null ? null : _sims[d.serial];
    if (d != null && s != null) s.target = shiftMeters(d.anchor, east: d.radiusM * 1.8 + 5);
  }

  void simulateReturn(String deviceId) {
    final d = _byId(deviceId);
    final s = d == null ? null : _sims[d.serial];
    if (d != null && s != null) s.target = d.anchor;
  }

  void clearDevices() {
    _devices = [];
    _emitDevices();
  }

  void resetDemo() {
    _seed();
    _emitDevices();
    _actCtl.add(List.of(_logs));
  }

  // ------------------------------------------------------------------ akun

  @override
  Stream<BackendUser?> authChanges() async* {
    yield _user;
    yield* _authCtl.stream;
  }

  Never _fail(String m) => throw BackendException(m);

  @override
  Future<void> signIn(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 400));
    if (email.trim().isEmpty || password.isEmpty) _fail('Isi email dan kata sandi');
    _user = BackendUser(uid: 'demo', name: 'Kemal', email: email.trim());
    _authCtl.add(_user);
  }

  @override
  Future<void> register(String name, String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 400));
    if (name.trim().isEmpty || email.trim().isEmpty || password.length < 6) {
      _fail('Lengkapi data (kata sandi minimal 6 karakter)');
    }
    _user = BackendUser(uid: 'demo', name: name.trim(), email: email.trim());
    _authCtl.add(_user);
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _authCtl.add(null);
  }

  @override
  Future<void> updateProfileName(String name) async {
    final u = _user;
    if (u == null) return;
    _user = BackendUser(uid: u.uid, name: name, email: u.email);
    _authCtl.add(_user);
  }

  // ------------------------------------------------------------------ data

  @override
  Stream<List<Device>> watchDevices() async* {
    yield _devices.map((d) => d.clone()).toList();
    yield* _devCtl.stream;
  }

  @override
  Stream<List<ActivityLog>> watchActivity() async* {
    yield List.of(_logs);
    yield* _actCtl.stream;
  }

  @override
  Future<TrackingFix?> lookup(String hardwareId, {String? claimCode}) async {
    await Future.delayed(const Duration(milliseconds: 1400)); // simulasi jaringan
    final s = _simFor(hardwareId);
    if (s == null) return null;
    return TrackingFix(
      hardwareId: hardwareId.trim().toUpperCase(),
      position: s.pos,
      battery: s.battery,
      at: DateTime.now(),
    );
  }

  @override
  Future<void> claim({
    required String hardwareId,
    String? claimCode,
    required String name,
    required DeviceCategory category,
    required double radiusM,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final serial = hardwareId.trim().toUpperCase();
    if (_devices.any((d) => d.serial == serial)) _fail('Perangkat ini sudah terdaftar');
    final s = _simFor(serial);
    if (s == null) _fail('Perangkat tidak ditemukan');
    final d = Device(
      id: 'd${DateTime.now().millisecondsSinceEpoch}',
      name: name, serial: serial, category: category,
      anchor: s.pos, radiusM: radiusM, battery: s.battery,
    );
    _devices = [..._devices, d];
    _bucket[d.id] = _currentBucket();
    _log(d, MoveKind.normal, 'Perangkat terhubung');
    _emitDevices();
  }

  @override
  Future<void> updateSettings(String id, {double? radiusM, bool? alarmEnabled, String? name}) async {
    final d = _byId(id);
    if (d == null) return;
    if (name != null && name.trim().isNotEmpty) d.name = name.trim();
    if (radiusM != null) d.radiusM = radiusM;
    if (alarmEnabled != null) d.secured = alarmEnabled;
    _evaluate(d, fromFix: false);
    _emitDevices();
  }

  @override
  Future<void> acknowledge(String id) async {
    final d = _byId(id);
    if (d == null) return;
    d.acknowledged = true;
    _emitDevices();
  }

  @override
  Future<void> confirmSafe(String id) async {
    final d = _byId(id);
    if (d == null) return;
    d.anchor = d.position;
    d.outside = false;
    d.acknowledged = false;
    _log(d, MoveKind.safe, 'Dikonfirmasi aman · titik pusat baru');
    _emitDevices();
  }

  @override
  Future<void> remove(String id) async {
    _devices = _devices.where((d) => d.id != id).toList();
    _emitDevices();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _authCtl.close();
    _devCtl.close();
    _actCtl.close();
  }
}
