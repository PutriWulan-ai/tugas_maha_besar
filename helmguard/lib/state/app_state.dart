import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

import '../core/app_config.dart';
import '../core/geo.dart';
import '../data/backend.dart';
import '../data/mock_backend.dart';
import '../models.dart';
import '../services/alarm_service.dart';

enum HomeMode { normal, alert, navigating }

/// State aplikasi. Sumber kebenaran ada di [backend] (server menghitung geofence);
/// kelas ini menampilkan datanya dan membunyikan alarm lokal saat peringatan MULAI aktif.
class AppState extends ChangeNotifier {
  AppState({required this.backend, required this.alarm}) {
    _authSub = backend.authChanges().listen(_onAuth);
  }

  final Backend backend;
  final AlarmService alarm;

  StreamSubscription<BackendUser?>? _authSub;
  StreamSubscription<List<Device>>? _devSub;
  StreamSubscription<List<ActivityLog>>? _actSub;
  final Map<String, bool> _wasActive = {};
  String? _pendingSelectSerial;

  // ---- akun ----
  bool authReady = false;
  BackendUser? user;
  bool get signedIn => user != null;
  String userName = 'Pengguna';
  String userInitials = 'PE';

  // ---- pengaturan ----
  /// Master switch "Peringatan perangkat": jika mati, tidak ada alarm/notifikasi sama sekali.
  bool notifOn = true;
  bool soundOn = true;
  bool vibrateOn = true;
  bool biometricOn = true;
  String language = 'Indonesia';

  // ---- perangkat & beranda ----
  List<Device> devices = [];
  String? selectedId;
  bool navigating = false;
  bool ringing = false; // sirine sedang berbunyi
  String? alertDeviceId;

  // ---- riwayat ----
  List<ActivityLog> logs = [];
  DeviceCategory? filterCategory; // null = semua perangkat
  HistoryPeriod period = HistoryPeriod.week;
  String query = '';

  MockBackend? get _mock {
    final b = backend;
    return b is MockBackend ? b : null;
  }

  /// True jika memakai data simulasi (menu demo aktif).
  bool get isMock => _mock != null;

  /// Backend nyata mewajibkan kode klaim (tertera di stiker perangkat).
  bool get requiresClaimCode => !isMock;

  Device? get selected {
    for (final d in devices) {
      if (d.id == selectedId) return d;
    }
    return devices.isEmpty ? null : devices.first;
  }

  Device? get alertDevice {
    for (final d in devices) {
      if (d.id == alertDeviceId) return d;
    }
    return null;
  }

  int get securedCount => devices.where((d) => d.secured).length;

  bool _alarmEnabled(Device d) => d.secured && notifOn;

  /// Peringatan "keluar radius" sedang aktif untuk perangkat ini.
  bool alertActive(Device d) => d.outside && _alarmEnabled(d) && !d.acknowledged;

  HomeMode get mode {
    final d = selected;
    if (d == null || !alertActive(d)) return HomeMode.normal;
    return navigating ? HomeMode.navigating : HomeMode.alert;
  }

  /// Posisi pengguna (HP). SIMULASI: titik di barat daya helm.
  /// TODO: ganti dengan GPS HP (package geolocator).
  LatLng get userPosition {
    final d = selected;
    if (d == null) return AppConfig.demoCenter;
    return shiftMeters(d.anchor, north: -(d.radiusM * 0.8 + 40), east: -(d.radiusM * 0.4 + 20));
  }

  /// "Pergerakan 2 Jam terakhir": entri riwayat perangkat dalam 2 jam (snapshot 30 menit + alarm).
  List<MovementEntry> movementsFor(Device d) {
    final cutoff = DateTime.now().subtract(const Duration(hours: 2));
    return [
      for (final l in logs)
        if (l.deviceId == d.id && l.at.isAfter(cutoff)) MovementEntry(formatTime(l.at), l.place, l.kind),
    ];
  }

  // =============================================================== akun & aliran data

  /// "Kemal Pasha" -> "KP", "Kemal" -> "KE". Publik agar bisa dipakai untuk pratinjau avatar.
  static String initialsOf(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    if (words.length >= 2) return (words[0][0] + words[1][0]).toUpperCase();
    final n = words.first;
    return (n.length >= 2 ? n.substring(0, 2) : n).toUpperCase();
  }

  void _onAuth(BackendUser? u) {
    final changedUser = u?.uid != user?.uid;
    user = u;
    authReady = true;
    if (u != null) {
      userName = u.name;
      userInitials = initialsOf(u.name);
    }
    if (changedUser) _restartData();
    notifyListeners();
  }

  void _restartData() {
    _devSub?.cancel();
    _actSub?.cancel();
    _devSub = null;
    _actSub = null;
    _silence();
    devices = [];
    logs = [];
    selectedId = null;
    alertDeviceId = null;
    navigating = false;
    _wasActive.clear();
    if (user != null) {
      _devSub = backend.watchDevices().listen(
            _onDevices,
            onError: (Object e) => debugPrint('watchDevices: $e'),
          );
      _actSub = backend.watchActivity().listen(
            _onActivity,
            onError: (Object e) => debugPrint('watchActivity: $e'),
          );
    }
  }

  Device? _byId(String id) {
    for (final d in devices) {
      if (d.id == id) return d;
    }
    return null;
  }

  void _onDevices(List<Device> incoming) {
    final ids = incoming.map((d) => d.id).toSet();
    devices.removeWhere((d) => !ids.contains(d.id));
    for (final nd in incoming) {
      final old = _byId(nd.id);
      if (old == null) {
        nd.trail.add(nd.position);
        devices.add(nd);
      } else {
        if (old.position != nd.position) {
          old.trail.add(nd.position);
          if (old.trail.length > 40) old.trail.removeAt(0);
        }
        old.copyFrom(nd);
      }
    }
    final pending = _pendingSelectSerial;
    if (pending != null) {
      for (final d in devices) {
        if (d.serial == pending) {
          selectedId = d.id;
          _pendingSelectSerial = null;
          break;
        }
      }
    }
    if (!devices.any((d) => d.id == selectedId)) {
      selectedId = devices.isEmpty ? null : devices.first.id;
    }
    _syncAlerts();
    notifyListeners();
  }

  void _onActivity(List<ActivityLog> list) {
    logs = list;
    notifyListeners();
  }

  // =============================================================== alarm

  /// Bunyikan / hentikan sirine saat status peringatan BERUBAH (bukan tiap update lokasi).
  /// Saat aplikasi tertutup, peringatan datang lewat push FCM dari server.
  void _syncAlerts() {
    for (final d in devices) {
      final active = alertActive(d);
      final was = _wasActive[d.id] ?? false;
      if (active && !was) {
        _raise(d);
      } else if (!active && was && alertDeviceId == d.id) {
        alertDeviceId = null;
        navigating = false;
        _silence();
      }
      _wasActive[d.id] = active;
    }
    _wasActive.removeWhere((id, _) => !devices.any((d) => d.id == id));
  }

  void _raise(Device d) {
    alertDeviceId = d.id;
    selectedId = d.id;
    navigating = false;
    ringing = true;
    alarm.start(
      title: 'PERINGATAN: ${d.name} keluar area aman!',
      body: '${d.serial} berada ${fmtMeters(d.distanceM)} dari titik pusat (radius ${fmtMeters(d.radiusM)}).',
      sound: soundOn,
      vibrate: vibrateOn,
    );
  }

  void _silence() {
    ringing = false;
    alarm.stop();
  }

  /// Matikan sirine saja (peringatan tetap tampil sampai Abaikan / Aman / helm kembali).
  void silenceAlarm() {
    if (!ringing) return;
    _silence();
    notifyListeners();
  }

  /// Jalankan panggilan backend tanpa memblokir UI; kegagalan hanya dicatat.
  void _bg(Future<void> Function() f) {
    f().catchError((Object e) => debugPrint('Backend: $e'));
  }

  // =============================================================== aksi pengguna

  /// Nyalakan / matikan alarm radius. Jika mati: tidak terjadi apa-apa saat keluar radius.
  void setAlarm(String id, bool on) {
    final d = _byId(id);
    if (d == null) return;
    d.secured = on; // optimistis; server mengonfirmasi lewat stream
    _syncAlerts();
    notifyListeners();
    _bg(() => backend.updateSettings(id, alarmEnabled: on));
  }

  void toggleSecured(String id, bool value) => setAlarm(id, value);

  void updateRadius(String id, double radiusM) {
    final d = _byId(id);
    if (d == null) return;
    d.radiusM = radiusM;
    notifyListeners();
    _bg(() => backend.updateSettings(id, radiusM: radiusM));
  }

  void follow() {
    navigating = true;
    _silence();
    notifyListeners();
  }

  void exitNavigation() {
    navigating = false;
    notifyListeners();
  }

  void ignoreAlert() {
    final d = selected;
    if (d == null) return;
    d.acknowledged = true;
    navigating = false;
    _syncAlerts();
    notifyListeners();
    _bg(() => backend.acknowledge(d.id));
  }

  /// "Aman": helm sudah ditemukan. Titik pusat radius dipindah ke lokasi helm saat ini.
  void markSafe() {
    final d = selected;
    if (d == null) return;
    d.anchor = d.position;
    d.outside = false;
    d.acknowledged = false;
    d.trail.clear();
    navigating = false;
    _syncAlerts();
    notifyListeners();
    _bg(() => backend.confirmSafe(d.id));
  }

  void selectDevice(String id) {
    selectedId = id;
    navigating = false;
    notifyListeners();
  }

  bool hasSerial(String serial) =>
      devices.any((d) => d.serial.toUpperCase() == serial.trim().toUpperCase());

  Future<TrackingFix?> findHardware(String serial, {String? claimCode}) =>
      backend.lookup(serial, claimCode: claimCode);

  /// Hubungkan hardware ke akun & mulai pemantauan. Melempar [BackendException] jika gagal.
  Future<void> claimDevice({
    required String serial,
    String? claimCode,
    required String name,
    required DeviceCategory category,
    required double radiusM,
  }) async {
    final id = serial.trim().toUpperCase();
    _pendingSelectSerial = id;
    try {
      await backend.claim(
        hardwareId: id, claimCode: claimCode, name: name, category: category, radiusM: radiusM,
      );
    } catch (_) {
      _pendingSelectSerial = null;
      rethrow;
    }
  }

  void removeDevice(String id) {
    _bg(() => backend.remove(id));
  }

  Future<void> signIn(String email, String password) => backend.signIn(email, password);
  Future<void> register(String name, String email, String password) =>
      backend.register(name, email, password);
  Future<void> signOut() => backend.signOut();

  Future<void> setName(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    await backend.updateProfileName(n);
  }

  // =============================================================== simulasi (hanya MockBackend)

  void simulateLeave() {
    final d = selected;
    if (d != null) _mock?.simulateLeave(d.id);
  }

  void simulateReturn() {
    final d = selected;
    if (d != null) _mock?.simulateReturn(d.id);
  }

  void clearDevices() => _mock?.clearDevices();

  void reset() {
    _silence();
    _mock?.resetDemo();
  }

  // =============================================================== riwayat

  void setCategory(DeviceCategory? c) {
    filterCategory = c;
    notifyListeners();
  }

  void setPeriod(HistoryPeriod p) {
    period = p;
    notifyListeners();
  }

  void setQuery(String q) {
    query = q;
    notifyListeners();
  }

  List<ActivityLog> get filteredLogs {
    final n = DateTime.now();
    final end = DateTime(n.year, n.month, n.day);
    final start = end.subtract(Duration(days: period.daysBack));
    final q = query.trim().toLowerCase();
    final list = logs.where((l) {
      final d = DateTime(l.at.year, l.at.month, l.at.day);
      if (d.isBefore(start) || d.isAfter(end)) return false;
      if (filterCategory != null && l.category != filterCategory) return false;
      if (q.isNotEmpty && !l.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
    list.sort((a, b) => b.at.compareTo(a.at));
    return list;
  }

  // =============================================================== pengaturan

  void setNotif(bool v) {
    notifOn = v;
    _syncAlerts();
    notifyListeners();
  }

  void setSound(bool v) {
    soundOn = v;
    notifyListeners();
  }

  void setVibrate(bool v) {
    vibrateOn = v;
    notifyListeners();
  }

  void setBiometric(bool v) {
    biometricOn = v;
    notifyListeners();
  }

  void setLanguage(String v) {
    language = v;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _devSub?.cancel();
    _actSub?.cancel();
    backend.dispose();
    alarm.dispose();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
