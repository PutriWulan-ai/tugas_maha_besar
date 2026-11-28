// Simulator hardware GPS: mengirim lokasi ke Edge Function `ingest` seperti perangkat 4G asli.
//   node scripts/simulate.mjs --id HG-0001 --secret <SECRET> [opsi]
// Opsi:
//   --url <ingest-url>  (default: https://zpvbbbjmwsdnvzqkhokk.supabase.co/functions/v1/ingest)
//   --scenario stay|leave|return   (default stay)
//   --lat/--lng      titik awal (default sekitar UTY)
//   --radius 50      radius di aplikasi (m), dipakai menentukan langkah "leave"
//   --after 3        mulai bergerak setelah N lokasi (scenario leave)
//   --count 20       jumlah lokasi yang dikirim
//   --tick 3         jeda antar kiriman (detik). Tanpa opsi ini mengikuti nextIntervalSec dari server.
//   --battery 85
// Contoh demo cepat (picu alarm):
//   node scripts/simulate.mjs --id HG-0001 --secret <SECRET> --scenario leave --radius 50 --tick 3
const args = {};
for (let i = 2; i < process.argv.length; i++) {
  const a = process.argv[i];
  if (a.startsWith('--')) args[a.slice(2)] = process.argv[i + 1]?.startsWith('--') ? true : process.argv[++i] ?? true;
}
const url = args.url ?? 'https://zpvbbbjmwsdnvzqkhokk.supabase.co/functions/v1/ingest';
const id = args.id, secret = args.secret;
if (!id || !secret) {
  console.error('Wajib: --id --secret (lihat komentar di atas file)');
  process.exit(1);
}
const scenario = String(args.scenario ?? 'stay');
const radius = Number(args.radius ?? 50);
const after = Number(args.after ?? 3);
const count = Number(args.count ?? 20);
const fixedTick = args.tick ? Number(args.tick) : null;
let battery = Number(args.battery ?? 85);
const start = { lat: Number(args.lat ?? -7.7478), lng: Number(args.lng ?? 110.362) };

const mLat = 111194.9;
const mLng = (lat) => mLat * Math.cos((lat * Math.PI) / 180);
const jitter = () => (Math.random() - 0.5) * 2; // +-1 m
const sleep = (s) => new Promise((r) => setTimeout(r, s * 1000));

let east = 0; // meter ke timur dari titik awal
for (let i = 0; i < count; i++) {
  let moving = false;
  if (scenario === 'leave' && i >= after) { east += radius * 0.6; moving = true; }
  if (scenario === 'return') { east = Math.max(0, east - radius); moving = east > 0; }
  const lat = start.lat + jitter() / mLat;
  const lng = start.lng + (east + jitter()) / mLng(start.lat);
  if (i % 10 === 9) battery = Math.max(1, battery - 1);

  const body = { id, lat, lng, battery, acc: 8, moving, ts: Math.floor(Date.now() / 1000) };
  let next = 300;
  try {
    const res = await fetch(url, {
      method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${secret}` },
      body: JSON.stringify(body),
    });
    const json = await res.json().catch(() => ({}));
    console.log(`#${i + 1} east=${Math.round(east)}m -> ${res.status}`, JSON.stringify(json));
    if (res.status === 401) { console.error('Secret / ID salah.'); process.exit(1); }
    next = Number(json.nextIntervalSec ?? 300);
  } catch (e) {
    console.error(`#${i + 1} gagal kirim:`, e.message);
  }
  if (i < count - 1) await sleep(fixedTick ?? next);
}
