import { admin, authUser } from '../_shared/db.ts';
import type { Sb } from '../_shared/db.ts';
import { ApiError, json, preflight } from '../_shared/http.ts';
import { decide } from '../_shared/geofence.ts';
import { fmtMeters } from '../_shared/geo.ts';
import { pushToUser } from '../_shared/push.ts';
import { CATEGORIES, MAX_RADIUS_M, MIN_RADIUS_M } from '../_shared/config.ts';
import { isValidId, iso, normCode, normId, safeEqual, sha256, toState } from '../_shared/common.ts';

/**
 * API untuk aplikasi (pengguna login). Satu endpoint dengan field `action`:
 *   lookup | claim | update | ack | safe | remove
 * Semua perubahan data perangkat lewat sini (klien tidak punya hak tulis ke tabel).
 */

// deno-lint-ignore no-explicit-any
type Body = Record<string, any>;

function idOf(v: unknown): string {
  const id = normId(v);
  if (!isValidId(id)) throw new ApiError(400, 'ID perangkat tidak valid.');
  return id;
}

function radiusOf(v: unknown): number {
  const r = Number(v);
  if (!Number.isFinite(r) || r < MIN_RADIUS_M || r > MAX_RADIUS_M) {
    throw new ApiError(400, `Radius harus ${MIN_RADIUS_M}-${MAX_RADIUS_M} meter.`);
  }
  return Math.round(r);
}

// ------------------------------------------------------------------ aksi

/** Cari hardware & lokasi GPS terakhirnya (sebelum diklaim). Respons seragam agar ID tidak bisa ditebak. */
async function lookup(sb: Sb, uid: string, b: Body) {
  const id = idOf(b.hardwareId);
  const code = normCode(b.claimCode);
  const { data: hw } = await sb.from('hardware')
    .select('owner_id, claim_code_hash, last_lat, last_lng, last_battery, last_at')
    .eq('id', id).maybeSingle();
  if (!hw) return { found: false };
  if (hw.owner_id && hw.owner_id !== uid) return { found: false };
  if (hw.claim_code_hash && !safeEqual(await sha256(code), String(hw.claim_code_hash))) return { found: false };
  if (hw.last_lat == null) return { found: false, reason: 'no_gps' };
  return {
    found: true, lat: hw.last_lat, lng: hw.last_lng,
    battery: hw.last_battery ?? 0, atMs: Date.parse(hw.last_at),
  };
}

/** Klaim hardware + simpan radius. Titik pusat = lokasi GPS terakhir hardware. */
async function claim(sb: Sb, uid: string, b: Body) {
  const id = idOf(b.hardwareId);
  const code = normCode(b.claimCode);
  const name = String(b.name ?? '').trim().slice(0, 40) || `Helm ${id}`;
  const category = String(b.category ?? 'lainnya');
  if (!CATEGORIES.includes(category)) throw new ApiError(400, 'Kategori tidak valid.');
  const radiusM = radiusOf(b.radiusM);

  const { data: hw } = await sb.from('hardware')
    .select('owner_id, claim_code_hash, last_lat, last_lng, last_battery')
    .eq('id', id).maybeSingle();
  if (!hw) throw new ApiError(404, 'Perangkat tidak ditemukan.');
  if (hw.owner_id) {
    throw new ApiError(409, hw.owner_id === uid ? 'Perangkat ini sudah terdaftar.' : 'Perangkat sudah dimiliki akun lain.');
  }
  if (hw.claim_code_hash && !safeEqual(await sha256(code), String(hw.claim_code_hash))) {
    throw new ApiError(403, 'Kode klaim salah.');
  }
  if (hw.last_lat == null) {
    throw new ApiError(412, 'GPS belum terdeteksi. Pastikan perangkat menyala di tempat terbuka.');
  }

  // compare-and-set: hanya satu akun yang bisa memenangkan klaim
  const now = Date.now();
  const { data: won } = await sb.from('hardware')
    .update({ owner_id: uid, claimed_at: iso(now) })
    .eq('id', id).is('owner_id', null).select('id');
  if (!won?.length) throw new ApiError(409, 'Perangkat sudah dimiliki akun lain.');

  const { error } = await sb.from('devices').insert({
    id, owner_id: uid, name, category, radius_m: radiusM, alarm_enabled: true,
    anchor_lat: hw.last_lat, anchor_lng: hw.last_lng, lat: hw.last_lat, lng: hw.last_lng,
    battery: hw.last_battery ?? 0, location: 'Titik awal pemantauan',
  });
  if (error) {
    await sb.from('hardware').update({ owner_id: null, claimed_at: null }).eq('id', id); // batalkan
    throw error;
  }
  await sb.from('timeline').insert({
    owner_id: uid, device_id: id, device_name: name, category, kind: 'normal',
    place: 'Perangkat terhubung', at: iso(now), lat: hw.last_lat, lng: hw.last_lng, distance_m: 0,
  });
  return { ok: true };
}

/** Ubah radius / alarm / nama, lalu evaluasi ulang terhadap lokasi terakhir. */
async function update(sb: Sb, uid: string, b: Body) {
  const id = idOf(b.deviceId);
  for (let attempt = 0; attempt < 3; attempt++) {
    const { data: dev } = await sb.from('devices').select('*').eq('id', id).eq('owner_id', uid).maybeSingle();
    if (!dev) throw new ApiError(404, 'Perangkat tidak ditemukan.');

    const prev = toState(dev);
    let name: string = dev.name;
    if (b.name !== undefined) name = String(b.name).trim().slice(0, 40) || dev.name;
    if (b.radiusM !== undefined) prev.radiusM = radiusOf(b.radiusM);
    let alarmJustEnabled = false;
    if (b.alarmEnabled !== undefined) {
      const on = b.alarmEnabled === true;
      alarmJustEnabled = on && !prev.alarmEnabled;
      prev.alarmEnabled = on;
    }

    const now = Date.now();
    const d = decide(prev, { nowMs: now, reason: 'settings', alarmJustEnabled });
    const { data: won, error } = await sb.from('devices')
      .update({
        name,
        radius_m: prev.radiusM,
        alarm_enabled: prev.alarmEnabled,
        outside: d.next.outside,
        acknowledged: d.next.acknowledged,
        last_alert_at_ms: d.next.lastAlertAtMs,
        distance_m: d.next.distanceM,
        interval_sec: d.next.intervalSec,
      })
      .eq('id', id).eq('last_fix_ms', dev.last_fix_ms) // compare-and-set terhadap kiriman hardware
      .select('id');
    if (error) throw error;
    if (!won?.length) continue;

    const rows = d.events.map((e) => ({
      owner_id: uid, device_id: id, device_name: name, category: dev.category, kind: e.kind,
      place: e.place, at: iso(now), lat: prev.position.lat, lng: prev.position.lng,
      distance_m: Math.round(d.next.distanceM),
    }));
    if (rows.length) await sb.from('timeline').insert(rows);
    if (d.notify) {
      try {
        await pushToUser(sb, uid, `PERINGATAN: ${name} keluar area aman!`,
          `${id} berada ${fmtMeters(d.next.distanceM)} dari titik pusat (radius ${fmtMeters(prev.radiusM)}).`,
          { type: 'left_radius', deviceId: id });
      } catch (e) {
        console.error('push gagal', e);
      }
    }
    return { ok: true };
  }
  throw new ApiError(409, 'Perangkat sedang diperbarui, coba lagi.');
}

/** "Abaikan": hentikan peringatan untuk kejadian keluar radius saat ini. */
async function ack(sb: Sb, uid: string, b: Body) {
  const { data } = await sb.from('devices').update({ acknowledged: true })
    .eq('id', idOf(b.deviceId)).eq('owner_id', uid).select('id');
  if (!data?.length) throw new ApiError(404, 'Perangkat tidak ditemukan.');
  return { ok: true };
}

/** "Aman": helm sudah ditemukan; titik pusat dipindah ke lokasi saat ini. */
async function safe(sb: Sb, uid: string, b: Body) {
  const id = idOf(b.deviceId);
  const { data: dev } = await sb.from('devices').select('*').eq('id', id).eq('owner_id', uid).maybeSingle();
  if (!dev) throw new ApiError(404, 'Perangkat tidak ditemukan.');
  await sb.from('devices').update({
    anchor_lat: dev.lat, anchor_lng: dev.lng, outside: false, acknowledged: false,
    last_alert_at_ms: 0, distance_m: 0,
  }).eq('id', id);
  await sb.from('timeline').insert({
    owner_id: uid, device_id: id, device_name: dev.name, category: dev.category, kind: 'safe',
    place: 'Dikonfirmasi aman · titik pusat baru', at: iso(Date.now()), lat: dev.lat, lng: dev.lng, distance_m: 0,
  });
  return { ok: true };
}

/** Hapus perangkat dari akun (hardware bisa diklaim ulang). */
async function remove(sb: Sb, uid: string, b: Body) {
  const id = idOf(b.deviceId);
  const { data } = await sb.from('devices').select('id').eq('id', id).eq('owner_id', uid).maybeSingle();
  if (!data) throw new ApiError(404, 'Perangkat tidak ditemukan.');
  await sb.from('timeline').delete().eq('device_id', id).eq('owner_id', uid);
  await sb.from('devices').delete().eq('id', id).eq('owner_id', uid);
  await sb.from('hardware').update({ owner_id: null, claimed_at: null }).eq('id', id);
  return { ok: true };
}

// ------------------------------------------------------------------ router

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return preflight();
  if (req.method !== 'POST') return json(405, { error: 'Metode tidak didukung.' });
  try {
    const user = await authUser(req);
    const body: Body = await req.json().catch(() => ({}));
    const sb = admin();
    switch (String(body.action)) {
      case 'lookup': return json(200, await lookup(sb, user.id, body));
      case 'claim': return json(200, await claim(sb, user.id, body));
      case 'update': return json(200, await update(sb, user.id, body));
      case 'ack': return json(200, await ack(sb, user.id, body));
      case 'safe': return json(200, await safe(sb, user.id, body));
      case 'remove': return json(200, await remove(sb, user.id, body));
      default: throw new ApiError(400, 'Aksi tidak dikenal.');
    }
  } catch (e) {
    if (e instanceof ApiError) return json(e.status, { error: e.message });
    console.error(e);
    return json(500, { error: 'Terjadi kesalahan pada server.' });
  }
});
