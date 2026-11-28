import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_config.dart';
import '../models.dart';
import 'backend.dart';

/// Backend Fase 1 (Supabase):
///  - Auth        : Supabase Auth (email + kata sandi)
///  - Data realtime: Postgres + Realtime (tabel devices & timeline, dilindungi RLS)
///  - Perubahan   : Edge Function `device-api` (klien tidak punya hak tulis ke tabel)
///  - Push        : FCM (opsional) - token disimpan lewat RPC register_push_token
/// Skema & fungsi server: lihat folder supabase/.
class SupabaseBackend implements Backend {
  SupabaseBackend._();

  static Future<SupabaseBackend> create() async {
    await Supabase.initialize(url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseAnonKey);
    final b = SupabaseBackend._();
    b._pushAuthSub = b._auth.onAuthStateChange.listen((s) {
      if (s.session?.user != null) {
        b._initPush();
      } else {
        b._tokenSub?.cancel();
      }
    });
    if (b._auth.currentUser != null) b._initPush();
    return b;
  }

  SupabaseClient get _c => Supabase.instance.client;
  GoTrueClient get _auth => _c.auth;

  StreamSubscription<AuthState>? _pushAuthSub;
  StreamSubscription<String>? _tokenSub;
  String? _currentToken;

  // ------------------------------------------------------------------ util

  /// Panggil Edge Function `device-api`.
  Future<Map<String, dynamic>> _api(String action, Map<String, dynamic> data) async {
    try {
      final r = await _c.functions.invoke('device-api', body: {'action': action, ...data});
      final d = r.data;
      return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    } on FunctionException catch (e) {
      final d = e.details;
      String? msg;
      if (d is Map && d['error'] is String) {
        msg = d['error'] as String;
      } else if (d is String && d.isNotEmpty) {
        msg = d;
      }
      throw BackendException(msg ?? 'Terjadi kesalahan (${e.status})');
    }
  }

  String _authMessage(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Email atau kata sandi salah';
    if (m.contains('not confirmed')) return 'Email belum dikonfirmasi. Cek kotak masuk kamu.';
    if (m.contains('already registered')) return 'Email sudah terdaftar';
    if (m.contains('rate limit') || m.contains('too many')) return 'Terlalu banyak percobaan, coba lagi nanti';
    if (m.contains('password')) return 'Kata sandi terlalu lemah (minimal 6 karakter)';
    if (m.contains('email') && m.contains('invalid')) return 'Format email tidak valid';
    return e.message;
  }

  static double _d(dynamic v) => (v as num).toDouble();

  // ------------------------------------------------------------------ akun

  BackendUser? _mapUser(User? u) {
    if (u == null) return null;
    final meta = (u.userMetadata?['name'] as String?)?.trim() ?? '';
    final name = meta.isNotEmpty ? meta : (u.email ?? 'Pengguna').split('@').first;
    return BackendUser(uid: u.id, name: name, email: u.email ?? '');
  }

  @override
  Stream<BackendUser?> authChanges() async* {
    yield _mapUser(_auth.currentUser);
    yield* _auth.onAuthStateChange.map((s) => _mapUser(s.session?.user));
  }

  @override
  Future<void> signIn(String email, String password) async {
    try {
      await _auth.signInWithPassword(email: email.trim(), password: password);
    } on AuthException catch (e) {
      throw BackendException(_authMessage(e));
    }
  }

  @override
  Future<void> register(String name, String email, String password) async {
    try {
      final r = await _auth.signUp(
        email: email.trim(),
        password: password,
        data: {'name': name.trim()},
      );
      if (r.session == null) {
        // "Confirm email" aktif di Supabase: pengguna harus klik tautan di email dulu.
        throw const BackendException('Pendaftaran berhasil. Cek email untuk konfirmasi, lalu masuk.');
      }
    } on AuthException catch (e) {
      throw BackendException(_authMessage(e));
    }
  }

  @override
  Future<void> signOut() async {
    final token = _currentToken;
    if (token != null) {
      try {
        await _c.rpc('unregister_push_token', params: {'p_token': token}); // berhenti menerima push
      } catch (_) {}
    }
    await _auth.signOut();
  }

  @override
  Future<void> updateProfileName(String name) async {
    await _auth.updateUser(UserAttributes(data: {'name': name}));
  }

  // ------------------------------------------------------------------ push (FCM, opsional)

  Future<void> _initPush() async {
    try {
      if (Firebase.apps.isEmpty) return; // push nonaktif: `flutterfire configure` belum dijalankan
      final m = FirebaseMessaging.instance;
      await m.requestPermission(alert: true, badge: true, sound: true);
      final token = await m.getToken();
      if (token != null) await _saveToken(token);
      await _tokenSub?.cancel();
      _tokenSub = m.onTokenRefresh.listen(_saveToken);
    } catch (e) {
      debugPrint('Inisialisasi push gagal: $e');
    }
  }

  Future<void> _saveToken(String token) async {
    _currentToken = token;
    await _c.rpc('register_push_token', params: {
      'p_token': token,
      'p_platform': defaultTargetPlatform.name,
    });
  }

  // ------------------------------------------------------------------ data realtime

  Device _deviceFrom(Map<String, dynamic> m) {
    final d = Device(
      id: m['id'] as String,
      name: (m['name'] as String?) ?? (m['id'] as String),
      serial: m['id'] as String,
      category: DeviceCategoryX.fromKey(m['category'] as String?),
      anchor: LatLng(_d(m['anchor_lat']), _d(m['anchor_lng'])),
      radiusM: _d(m['radius_m']),
      battery: (m['battery'] as num?)?.toInt() ?? 0,
      location: (m['location'] as String?) ?? 'Titik awal pemantauan',
      secured: m['alarm_enabled'] != false,
      position: (m['lat'] == null || m['lng'] == null) ? null : LatLng(_d(m['lat']), _d(m['lng'])),
      lastSeen: DateTime.tryParse((m['last_seen'] as String?) ?? '')?.toLocal(),
    );
    d.outside = m['outside'] == true;
    d.acknowledged = m['acknowledged'] == true;
    return d;
  }

  @override
  Stream<List<Device>> watchDevices() {
    final uid = _auth.currentUser?.id;
    if (uid == null) return const Stream.empty();
    return _c
        .from('devices')
        .stream(primaryKey: ['id'])
        .eq('owner_id', uid)
        .map((rows) => rows.map(_deviceFrom).toList());
  }

  @override
  Stream<List<ActivityLog>> watchActivity() {
    final uid = _auth.currentUser?.id;
    if (uid == null) return const Stream.empty();
    // Stream hanya mendukung satu filter -> periode (7 hari / sebulan) disaring di aplikasi.
    return _c
        .from('timeline')
        .stream(primaryKey: ['id'])
        .eq('owner_id', uid)
        .order('at', ascending: false)
        .limit(400)
        .map((rows) => rows
            .map((m) => ActivityLog(
                  deviceId: (m['device_id'] as String?) ?? '',
                  name: (m['device_name'] as String?) ?? '-',
                  place: (m['place'] as String?) ?? '-',
                  category: DeviceCategoryX.fromKey(m['category'] as String?),
                  at: DateTime.parse(m['at'] as String).toLocal(),
                  kind: MoveKindX.fromKey(m['kind'] as String?),
                ))
            .toList());
  }

  // ------------------------------------------------------------------ perangkat (Edge Function)

  @override
  Future<TrackingFix?> lookup(String hardwareId, {String? claimCode}) async {
    final r = await _api('lookup', {
      'hardwareId': hardwareId.trim(),
      'claimCode': claimCode ?? '',
    });
    if (r['found'] != true) return null;
    return TrackingFix(
      hardwareId: hardwareId.trim().toUpperCase(),
      position: LatLng(_d(r['lat']), _d(r['lng'])),
      battery: (r['battery'] as num?)?.toInt() ?? 0,
      at: DateTime.fromMillisecondsSinceEpoch((r['atMs'] as num?)?.toInt() ?? 0),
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
    await _api('claim', {
      'hardwareId': hardwareId.trim(),
      'claimCode': claimCode ?? '',
      'name': name,
      'category': category.key,
      'radiusM': radiusM,
    });
  }

  @override
  Future<void> updateSettings(String id, {double? radiusM, bool? alarmEnabled, String? name}) async {
    await _api('update', {
      'deviceId': id,
      if (radiusM != null) 'radiusM': radiusM,
      if (alarmEnabled != null) 'alarmEnabled': alarmEnabled,
      if (name != null) 'name': name,
    });
  }

  @override
  Future<void> acknowledge(String id) async {
    await _api('ack', {'deviceId': id});
  }

  @override
  Future<void> confirmSafe(String id) async {
    await _api('safe', {'deviceId': id});
  }

  @override
  Future<void> remove(String id) async {
    await _api('remove', {'deviceId': id});
  }

  @override
  void dispose() {
    _pushAuthSub?.cancel();
    _tokenSub?.cancel();
  }
}
