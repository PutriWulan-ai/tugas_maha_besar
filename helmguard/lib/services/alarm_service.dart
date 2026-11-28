import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Antarmuka alarm, agar mudah diganti / di-mock saat testing.
abstract class AlarmService {
  Future<void> init();
  Future<void> start({
    required String title,
    required String body,
    bool sound = true,
    bool vibrate = true,
  });
  Future<void> stop();
  bool get isRinging;
  Future<void> dispose();
}

/// Alarm lokal: sirine (loop) + getar + notifikasi sistem.
class LocalAlarmService implements AlarmService {
  static const _notifId = 1001;

  final AudioPlayer _player = AudioPlayer();
  final FlutterLocalNotificationsPlugin _notif = FlutterLocalNotificationsPlugin();
  Timer? _vibTimer;
  bool _ringing = false;
  bool _notifReady = false;

  @override
  bool get isRinging => _ringing;

  @override
  Future<void> init() async {
    try {
      await _notif.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
      );
      final android = _notif.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      // Channel 'helm_alarm' juga dipakai push FCM dari server (lihat supabase/functions/_shared/push.ts).
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        'helm_alarm',
        'Peringatan Helm',
        description: 'Alarm ketika helm keluar dari radius aman',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ));
      await android?.requestNotificationsPermission();
      _notifReady = true;
    } catch (e) {
      debugPrint('Notifikasi tidak dapat diinisialisasi: $e');
    }
  }

  @override
  Future<void> start({
    required String title,
    required String body,
    bool sound = true,
    bool vibrate = true,
  }) async {
    if (_ringing) return;
    _ringing = true;

    if (sound) {
      try {
        await _player.setReleaseMode(ReleaseMode.loop);
        await _player.play(AssetSource('sounds/alarm.wav'));
      } catch (e) {
        debugPrint('Gagal memutar sirine: $e');
      }
    }

    if (vibrate) {
      HapticFeedback.heavyImpact();
      _vibTimer = Timer.periodic(const Duration(milliseconds: 900), (_) => HapticFeedback.heavyImpact());
    }

    if (_notifReady) {
      try {
        await _notif.show(
          id: _notifId,
          title: title,
          body: body,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'helm_alarm',
              'Peringatan Helm',
              channelDescription: 'Alarm ketika helm keluar dari radius aman',
              importance: Importance.max,
              priority: Priority.high,
              category: AndroidNotificationCategory.alarm,
              playSound: true,
              enableVibration: true,
              visibility: NotificationVisibility.public,
            ),
            iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true, presentBadge: true),
          ),
        );
      } catch (e) {
        debugPrint('Gagal menampilkan notifikasi: $e');
      }
    }
  }

  @override
  Future<void> stop() async {
    _ringing = false;
    _vibTimer?.cancel();
    _vibTimer = null;
    try {
      await _player.stop();
    } catch (_) {}
    if (_notifReady) {
      try {
        await _notif.cancel(id: _notifId);
      } catch (_) {}
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _player.dispose();
  }
}
