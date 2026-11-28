import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'core/geo.dart';

enum DeviceCategory { kendaraan, perlengkapanKendaraan, elektronik, tas, lainnya }

extension DeviceCategoryX on DeviceCategory {
  String get label => switch (this) {
        DeviceCategory.kendaraan => 'Kendaraan',
        DeviceCategory.perlengkapanKendaraan => 'Perlengkapan Kendaraan',
        DeviceCategory.elektronik => 'Elektronik',
        DeviceCategory.tas => 'Tas',
        DeviceCategory.lainnya => 'Lainnya',
      };

  IconData get icon => switch (this) {
        DeviceCategory.kendaraan => Icons.directions_car_outlined,
        DeviceCategory.perlengkapanKendaraan => Icons.sports_motorsports_outlined,
        DeviceCategory.elektronik => Icons.photo_camera_outlined,
        DeviceCategory.tas => Icons.work_outline,
        DeviceCategory.lainnya => Icons.inventory_2_outlined,
      };

  /// Nama yang disimpan di backend (sama dengan CATEGORIES di supabase/functions/_shared/config.ts).
  String get key => name;

  static DeviceCategory fromKey(String? v) => DeviceCategory.values.firstWhere(
        (c) => c.name == v,
        orElse: () => DeviceCategory.lainnya,
      );
}

enum HistoryPeriod { today, week, month }

extension HistoryPeriodX on HistoryPeriod {
  String get label => switch (this) {
        HistoryPeriod.today => 'Hari Ini',
        HistoryPeriod.week => '7 hari terakhir',
        HistoryPeriod.month => 'Sebulan',
      };

  String get summary => switch (this) {
        HistoryPeriod.today => 'hari ini',
        HistoryPeriod.week => '7 hari terakhir',
        HistoryPeriod.month => 'sebulan terakhir',
      };

  /// Jumlah hari ke belakang (inklusif hari ini).
  int get daysBack => switch (this) {
        HistoryPeriod.today => 0,
        HistoryPeriod.week => 6,
        HistoryPeriod.month => 29,
      };
}

enum MoveKind { normal, alert, safe }

extension MoveKindX on MoveKind {
  static MoveKind fromKey(String? v) => switch (v) {
        'alert' => MoveKind.alert,
        'safe' => MoveKind.safe,
        _ => MoveKind.normal,
      };
}

/// Perangkat hardware GPS yang dipantau (cermin dokumen devices/{id} di backend).
class Device {
  Device({
    required this.id,
    required this.name,
    required this.serial,
    required this.category,
    required this.anchor,
    required this.radiusM,
    required this.battery,
    this.location = 'Titik awal pemantauan',
    this.secured = true,
    LatLng? position,
    this.lastSeen,
  }) : position = position ?? anchor;

  final String id;
  String name;
  final String serial; // ID hardware
  DeviceCategory category;

  /// Titik pusat radius aman.
  LatLng anchor;

  /// Lokasi GPS terbaru dari hardware.
  LatLng position;

  /// Radius maksimal dari [anchor] dalam meter.
  double radiusM;

  int battery;
  String location;

  /// Alarm radius aktif (Mode Aman). Jika false, keluar radius tidak memicu apa pun.
  bool secured;

  /// Helm sedang berada di luar radius (ditentukan server / simulasi).
  bool outside = false;

  /// Pengguna sudah memilih "Abaikan" untuk kejadian keluar radius saat ini.
  bool acknowledged = false;

  DateTime? lastSeen;

  /// Jejak lokal posisi terbaru (hanya untuk tampilan peta).
  final List<LatLng> trail = [];

  double get distanceM => distanceBetween(anchor, position);

  String get shortCode => serial.length <= 2 ? serial : serial.substring(0, 2);

  Device clone() {
    final d = Device(
      id: id, name: name, serial: serial, category: category, anchor: anchor,
      radiusM: radiusM, battery: battery, location: location, secured: secured,
      position: position, lastSeen: lastSeen,
    );
    d.outside = outside;
    d.acknowledged = acknowledged;
    return d;
  }

  /// Salin status dari [o] (data dari backend) tanpa menghapus [trail] lokal.
  void copyFrom(Device o) {
    name = o.name;
    category = o.category;
    anchor = o.anchor;
    position = o.position;
    radiusM = o.radiusM;
    battery = o.battery;
    location = o.location;
    secured = o.secured;
    outside = o.outside;
    acknowledged = o.acknowledged;
    lastSeen = o.lastSeen;
  }
}

class MovementEntry {
  const MovementEntry(this.time, this.place, this.kind);
  final String time;
  final String place;
  final MoveKind kind;
}

/// Satu entri riwayat: snapshot lokasi tiap 30 menit atau kejadian alarm.
class ActivityLog {
  const ActivityLog({
    this.deviceId = '',
    required this.name,
    required this.place,
    required this.category,
    required this.at,
    this.kind = MoveKind.normal,
  });

  final String deviceId;
  final String name;
  final String place;
  final DeviceCategory category;
  final DateTime at;
  final MoveKind kind;

  bool get danger => kind == MoveKind.alert;
}

const _months = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String formatTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';
