import test from 'node:test';
import assert from 'node:assert/strict';
import { decide, suggestInterval } from './geofence.ts';
import type { DeviceState } from './geofence.ts';
import { HISTORY_BUCKET_MS, REALERT_MS } from './config.ts';

// 1 derajat lintang ~ 111195 m -> helper menggeser titik ke utara (meter)
const P = (m: number) => ({ lat: m / 111194.9, lng: 0 });
const NOW = 10 * HISTORY_BUCKET_MS + 1000;
const BUCKET = Math.floor(NOW / HISTORY_BUCKET_MS);

function base(over: Partial<DeviceState> = {}): DeviceState {
  return {
    anchor: P(0), position: P(0), radiusM: 50, alarmEnabled: true, outside: false,
    acknowledged: false, lastAlertAtMs: 0, lastSnapshotBucket: BUCKET, battery: 80, ...over,
  };
}

test('di dalam radius: tidak ada event', () => {
  const d = decide(base(), { nowMs: NOW, reason: 'fix', pos: P(20) });
  assert.equal(d.next.outside, false);
  assert.equal(d.events.length, 0);
  assert.equal(d.notify, false);
});

test('di dalam margin (radius+3) belum dianggap keluar', () => {
  assert.equal(decide(base(), { nowMs: NOW, reason: 'fix', pos: P(52) }).next.outside, false);
});

test('keluar radius memicu alert + push', () => {
  const d = decide(base(), { nowMs: NOW, reason: 'fix', pos: P(80) });
  assert.equal(d.next.outside, true);
  assert.equal(d.notify, true);
  assert.equal(d.events.length, 1);
  assert.equal(d.events[0].kind, 'alert');
  assert.equal(d.next.lastAlertAtMs, NOW);
});

test('alarm nonaktif: tidak terjadi apa-apa (tanpa event & push)', () => {
  const d = decide(base({ alarmEnabled: false }), { nowMs: NOW, reason: 'fix', pos: P(200) });
  assert.equal(d.next.outside, true);
  assert.equal(d.notify, false);
  assert.equal(d.events.length, 0);
});

test('kembali ke dalam: event safe; histeresis menahan di area batas', () => {
  const s = base({ outside: true, position: P(80), lastAlertAtMs: NOW - 1000 });
  assert.equal(decide(s, { nowMs: NOW, reason: 'fix', pos: P(48) }).next.outside, true);
  const back = decide(s, { nowMs: NOW, reason: 'fix', pos: P(30) });
  assert.equal(back.next.outside, false);
  assert.equal(back.events[0].kind, 'safe');
  assert.equal(back.next.lastAlertAtMs, 0);
});

test('push diulang tiap 5 menit selama belum di-Abaikan', () => {
  const s = base({ outside: true, position: P(80), lastAlertAtMs: NOW - REALERT_MS - 1 });
  assert.equal(decide(s, { nowMs: NOW, reason: 'fix', pos: P(90) }).notify, true);
  const early = base({ outside: true, position: P(80), lastAlertAtMs: NOW - 60_000 });
  assert.equal(decide(early, { nowMs: NOW, reason: 'fix', pos: P(90) }).notify, false);
  const ack = base({ outside: true, acknowledged: true, lastAlertAtMs: NOW - REALERT_MS - 1 });
  assert.equal(decide(ack, { nowMs: NOW, reason: 'fix', pos: P(90) }).notify, false);
});

test('alarm dinyalakan saat helm sudah di luar: push langsung', () => {
  const s = base({ outside: true, position: P(120) });
  assert.equal(decide(s, { nowMs: NOW, reason: 'settings', alarmJustEnabled: true }).notify, true);
});

test('radius diperbesar sehingga helm kembali di dalam: event safe', () => {
  const s = base({ outside: true, position: P(80), radiusM: 200 });
  const d = decide(s, { nowMs: NOW, reason: 'settings' });
  assert.equal(d.next.outside, false);
  assert.equal(d.events[0].kind, 'safe');
});

test('riwayat hanya 1 snapshot per 30 menit', () => {
  const same = decide(base(), { nowMs: NOW + 60_000, reason: 'fix', pos: P(5) });
  assert.equal(same.snapshotBucket, null);
  const next = decide(base(), { nowMs: NOW + HISTORY_BUCKET_MS, reason: 'fix', pos: P(5) });
  assert.equal(next.snapshotBucket, BUCKET + 1);
  assert.equal(next.events.filter((e) => e.snapshot).length, 1);
  assert.equal(next.next.lastSnapshotBucket, BUCKET + 1);
  assert.equal(decide(base({ lastSnapshotBucket: -1 }), { nowMs: NOW, reason: 'settings' }).snapshotBucket, null);
});

test('interval yang disarankan', () => {
  const o = { armed: true, outside: false, distanceM: 5, radiusM: 50, battery: 80, moving: false };
  assert.equal(suggestInterval(o), 300);
  assert.equal(suggestInterval({ ...o, moving: true }), 60);
  assert.equal(suggestInterval({ ...o, outside: true }), 60);
  assert.equal(suggestInterval({ ...o, distanceM: 40 }), 120);
  assert.equal(suggestInterval({ ...o, battery: 10 }), 600);
  assert.equal(suggestInterval({ ...o, outside: true, battery: 10 }), 120);
  assert.equal(suggestInterval({ ...o, armed: false }), 600);
});
