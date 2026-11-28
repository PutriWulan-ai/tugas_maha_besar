import type { DeviceState } from './geofence.ts';

export async function sha256(s: string): Promise<string> {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/** Perbandingan waktu-konstan untuk string (hash heksadesimal). */
export function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length || a.length === 0) return false;
  let r = 0;
  for (let i = 0; i < a.length; i++) r |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return r === 0;
}

export const normId = (v: unknown): string => String(v ?? '').trim().toUpperCase();
export const isValidId = (id: string): boolean => /^[A-Z0-9-]{4,40}$/.test(id);

/** Kode klaim: huruf besar + angka saja (strip spasi/strip). */
export const normCode = (v: unknown): string =>
  String(v ?? '').toUpperCase().replace(/[^A-Z0-9]/g, '');

export const validLatLng = (lat: number, lng: number): boolean =>
  Number.isFinite(lat) && Number.isFinite(lng) && Math.abs(lat) <= 90 && Math.abs(lng) <= 180;

export const iso = (ms: number): string => new Date(ms).toISOString();

/** Baris tabel `devices` -> DeviceState untuk logika geofence. */
// deno-lint-ignore no-explicit-any
export function toState(d: any): DeviceState {
  return {
    anchor: { lat: Number(d.anchor_lat), lng: Number(d.anchor_lng) },
    position: { lat: Number(d.lat), lng: Number(d.lng) },
    radiusM: Number(d.radius_m),
    alarmEnabled: d.alarm_enabled !== false,
    outside: d.outside === true,
    acknowledged: d.acknowledged === true,
    lastAlertAtMs: Number(d.last_alert_at_ms ?? 0),
    lastSnapshotBucket: Number(d.last_snapshot_bucket ?? -1),
    battery: Number(d.battery ?? 0),
  };
}
