import { HISTORY_BUCKET_MS, INTERVAL, REALERT_MS } from './config.ts';
import { clamp, distanceM, fmtMeters } from './geo.ts';
import type { LatLng } from './geo.ts';

/** Status geofence sebuah perangkat (subset baris tabel devices). */
export interface DeviceState {
  anchor: LatLng;
  position: LatLng;
  radiusM: number;
  alarmEnabled: boolean;
  outside: boolean;
  acknowledged: boolean;
  lastAlertAtMs: number;
  lastSnapshotBucket: number;
  battery: number;
}

export interface DecideInput {
  nowMs: number;
  /** 'fix' = lokasi baru dari hardware; 'settings' = radius/alarm diubah pengguna. */
  reason: 'fix' | 'settings';
  pos?: LatLng;
  battery?: number;
  accuracyM?: number;
  moving?: boolean;
  alarmJustEnabled?: boolean;
}

export interface TimelineDraft {
  kind: 'alert' | 'safe' | 'normal';
  place: string;
  snapshot: boolean;
}

export interface Decision {
  next: {
    position: LatLng;
    battery: number;
    outside: boolean;
    acknowledged: boolean;
    lastAlertAtMs: number;
    lastSnapshotBucket: number;
    distanceM: number;
    intervalSec: number;
  };
  events: TimelineDraft[];
  /** Kirim push notification sekarang. */
  notify: boolean;
  /** Bucket 30 menit baru (null jika tidak ada snapshot). */
  snapshotBucket: number | null;
}

/**
 * Inti logika: tentukan status baru berdasarkan lokasi / pengaturan.
 * - Keluar jika jarak > radius + margin (margin = akurasi GPS, 3-30 m).
 * - Kembali jika jarak <= radius - margin (histeresis, mencegah alarm bolak-balik).
 * - Jika alarm nonaktif: status tetap dihitung tetapi TIDAK ada event/push.
 */
export function decide(prev: DeviceState, inp: DecideInput): Decision {
  const pos = inp.pos ?? prev.position;
  const battery = inp.battery ?? prev.battery;
  const dist = distanceM(prev.anchor, pos);
  const margin = clamp(inp.accuracyM ?? 3, 3, 30);
  const leaveAt = prev.radiusM + margin;
  const returnAt = prev.radiusM - Math.min(margin, prev.radiusM * 0.5);

  let outside = prev.outside;
  if (!prev.outside && dist > leaveAt) outside = true;
  else if (prev.outside && dist <= returnAt) outside = false;

  const armed = prev.alarmEnabled;
  let acknowledged = prev.acknowledged;
  let lastAlertAtMs = prev.lastAlertAtMs;
  let notify = false;
  const events: TimelineDraft[] = [];

  if (outside && !prev.outside) {
    acknowledged = false;
    if (armed) {
      events.push({ kind: 'alert', place: `Di luar radius · ${fmtMeters(dist)}`, snapshot: false });
      notify = true;
      lastAlertAtMs = inp.nowMs;
    }
  } else if (!outside && prev.outside) {
    acknowledged = false;
    lastAlertAtMs = 0;
    if (armed) events.push({ kind: 'safe', place: 'Kembali ke dalam radius', snapshot: false });
  } else if (outside && armed && !acknowledged) {
    if (inp.alarmJustEnabled) {
      notify = true;
      lastAlertAtMs = inp.nowMs;
    } else if (inp.reason === 'fix' && inp.nowMs - lastAlertAtMs >= REALERT_MS) {
      notify = true; // pengingat berulang selama belum di-Abaikan
      lastAlertAtMs = inp.nowMs;
    }
  }

  let snapshotBucket: number | null = null;
  let lastSnapshotBucket = prev.lastSnapshotBucket;
  if (inp.reason === 'fix') {
    const b = Math.floor(inp.nowMs / HISTORY_BUCKET_MS);
    if (b !== prev.lastSnapshotBucket) {
      snapshotBucket = b;
      lastSnapshotBucket = b;
      events.push({ kind: outside && armed ? 'alert' : 'normal', place: '', snapshot: true });
    }
  }

  const intervalSec = suggestInterval({
    armed,
    outside: outside && armed,
    distanceM: dist,
    radiusM: prev.radiusM,
    battery,
    moving: inp.moving ?? false,
  });

  return {
    next: {
      position: pos,
      battery,
      outside,
      acknowledged,
      lastAlertAtMs,
      lastSnapshotBucket,
      distanceM: dist,
      intervalSec,
    },
    events,
    notify,
    snapshotBucket,
  };
}

/**
 * Interval kirim lokasi yang disarankan server ke hardware (detik, 60-600):
 *  - alarm mati                    -> 600 (hemat baterai)
 *  - di luar radius / bergerak     -> 60  (lacak rapat)
 *  - mendekati batas (>70% radius) -> 120
 *  - baterai <= 20%                -> 600 (kecuali sedang alarm -> 120)
 *  - normal (parkir, di dalam)     -> 300
 */
export function suggestInterval(o: {
  armed: boolean;
  outside: boolean;
  distanceM: number;
  radiusM: number;
  battery: number;
  moving: boolean;
}): number {
  const lowBattery = o.battery > 0 && o.battery <= 20;
  if (!o.armed) return INTERVAL.max;
  if (o.outside) return lowBattery ? INTERVAL.near : INTERVAL.min;
  if (lowBattery) return INTERVAL.max;
  if (o.moving) return INTERVAL.min;
  if (o.distanceM > o.radiusM * 0.7) return INTERVAL.near;
  return INTERVAL.normal;
}
