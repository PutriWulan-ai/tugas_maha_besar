import { admin } from '../_shared/db.ts';
import { ApiError, json, preflight } from '../_shared/http.ts';
import { decide } from '../_shared/geofence.ts';
import { fmtMeters } from '../_shared/geo.ts';
import { reverseGeocode } from '../_shared/geocode.ts';
import { pushToUser } from '../_shared/push.ts';
import { keepRawFixes } from '../_shared/config.ts';
import { isValidId, iso, normId, safeEqual, sha256, toState, validLatLng } from '../_shared/common.ts';

/**
 * Endpoint untuk hardware GPS (4G/LTE).
 *   POST /functions/v1/ingest
 *   Authorization: Bearer <secret perangkat>
 *   {"id":"HG-0001","lat":-7.7478,"lng":110.362,"battery":85,"ts":1767225600,"acc":8,"moving":false}
 * Respons menyertakan `nextIntervalSec` = interval kirim berikutnya yang disarankan server.
 */
Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return preflight();
  if (req.method !== 'POST') return json(405, { error: 'method_not_allowed' });
  try {
    const b = await req.json().catch(() => ({}));
    const id = normId(b.id);
    const lat = Number(b.lat);
    const lng = Number(b.lng);
    if (!isValidId(id) || !validLatLng(lat, lng)) return json(400, { error: 'invalid_payload' });

    const sb = admin();

    // --- autentikasi hardware (respons sama untuk ID salah / secret salah) ---
    const header = req.headers.get('authorization') ?? '';
    const secret = header.startsWith('Bearer ') ? header.slice(7).trim() : '';
    const { data: hw } = await sb.from('hardware').select('secret_hash, owner_id').eq('id', id).maybeSingle();
    const given = await sha256(secret);
    if (!hw || !safeEqual(given, String(hw.secret_hash ?? ''))) return json(401, { error: 'unauthorized' });

    const now = Date.now();
    let fixMs = Number(b.ts) > 0 ? Number(b.ts) * 1000 : now;
    if (Math.abs(fixMs - now) > 24 * 3600 * 1000) fixMs = now; // jam hardware tidak dipercaya
    const battery = Number.isFinite(Number(b.battery))
      ? Math.max(0, Math.min(100, Math.round(Number(b.battery))))
      : undefined;
    const accuracyM = Number.isFinite(Number(b.acc)) ? Number(b.acc) : undefined;
    const moving = b.moving === true;

    // --- belum diklaim pengguna: simpan lokasi terakhir saja (untuk "Cari Perangkat") ---
    if (!hw.owner_id) {
      await sb.from('hardware')
        .update({ last_lat: lat, last_lng: lng, last_battery: battery ?? 0, last_at: iso(fixMs) })
        .eq('id', id);
      return json(200, { ok: true, claimed: false, nextIntervalSec: 300 });
    }

    // --- sudah diklaim: geofence dengan compare-and-set (aman terhadap kiriman bersamaan) ---
    for (let attempt = 0; attempt < 3; attempt++) {
      const { data: dev } = await sb.from('devices').select('*').eq('id', id).maybeSingle();
      if (!dev) return json(409, { error: 'device_not_found' });
      if (fixMs <= Number(dev.last_fix_ms ?? 0)) {
        return json(200, { ok: true, claimed: true, stale: true, nextIntervalSec: Number(dev.interval_sec ?? 300) });
      }

      const d = decide(toState(dev), { nowMs: fixMs, reason: 'fix', pos: { lat, lng }, battery, accuracyM, moving });
      const { data: won, error } = await sb.from('devices')
        .update({
          lat, lng,
          battery: d.next.battery,
          outside: d.next.outside,
          acknowledged: d.next.acknowledged,
          last_alert_at_ms: d.next.lastAlertAtMs,
          last_snapshot_bucket: d.next.lastSnapshotBucket,
          last_fix_ms: fixMs,
          last_seen: iso(fixMs),
          distance_m: d.next.distanceM,
          interval_sec: d.next.intervalSec,
        })
        .eq('id', id)
        .eq('last_fix_ms', dev.last_fix_ms) // compare-and-set
        .select('id');
      if (error) throw error;
      if (!won?.length) continue; // kalah balapan -> baca ulang & coba lagi

      const base = {
        owner_id: dev.owner_id, device_id: id, device_name: dev.name, category: dev.category,
        at: iso(fixMs), lat, lng, distance_m: Math.round(d.next.distanceM),
      };
      const place0 = `${lat.toFixed(5)}, ${lng.toFixed(5)}`;
      const alerts = d.events.filter((e) => !e.snapshot).map((e) => ({ ...base, kind: e.kind, place: e.place }));
      if (alerts.length) await sb.from('timeline').insert(alerts);
      const snap = d.events.find((e) => e.snapshot);
      if (snap && d.snapshotBucket !== null) {
        // unik (device_id, bucket) => idempoten; satu snapshot per 30 menit
        await sb.from('timeline').upsert(
          { ...base, kind: snap.kind, place: place0, bucket: d.snapshotBucket },
          { onConflict: 'device_id,bucket', ignoreDuplicates: true },
        );
      }
      if (keepRawFixes()) {
        await sb.from('fixes').insert({ device_id: id, at: iso(fixMs), lat, lng, battery: d.next.battery });
      }

      if (d.notify) {
        try {
          await pushToUser(
            sb, String(dev.owner_id),
            `PERINGATAN: ${dev.name} keluar area aman!`,
            `${id} berada ${fmtMeters(d.next.distanceM)} dari titik pusat (radius ${fmtMeters(Number(dev.radius_m))}).`,
            { type: 'left_radius', deviceId: id },
          );
        } catch (e) {
          console.error('push gagal', e);
        }
      }

      if (snap && d.snapshotBucket !== null) {
        try {
          const place = await reverseGeocode(lat, lng);
          if (place) {
            await sb.from('timeline').update({ place }).eq('device_id', id).eq('bucket', d.snapshotBucket);
            await sb.from('devices').update({ location: place }).eq('id', id);
          }
        } catch (e) {
          console.error('geocode gagal', e);
        }
      }

      return json(200, {
        ok: true, claimed: true,
        outside: d.next.outside,
        distanceM: Math.round(d.next.distanceM),
        nextIntervalSec: d.next.intervalSec,
      });
    }
    return json(409, { error: 'busy' });
  } catch (e) {
    if (e instanceof ApiError) return json(e.status, { error: e.message });
    console.error(e);
    return json(500, { error: 'server_error' });
  }
});
