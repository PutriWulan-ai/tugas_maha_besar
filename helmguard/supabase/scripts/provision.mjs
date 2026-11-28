// Mendaftarkan hardware baru (dijalankan ADMIN / saat produksi). Tanpa dependensi (Node 18+).
//   SUPABASE_SERVICE_ROLE_KEY=<kunci service_role> node scripts/provision.mjs --id HG-0001
// Opsional: SUPABASE_URL (default proyek HelmGuard), --force (buat ulang secret & kode klaim).
//
// PERINGATAN: kunci service_role = akses penuh ke database. Jangan masukkan ke aplikasi, Git, atau chat.
// Cetak: ID, SECRET (diflash ke hardware) dan KODE KLAIM (dicetak di stiker/QR).
import { createHash, randomBytes, randomInt } from 'node:crypto';

const args = {};
for (let i = 2; i < process.argv.length; i++) {
  const a = process.argv[i];
  if (a.startsWith('--')) args[a.slice(2)] = process.argv[i + 1]?.startsWith('--') ? true : process.argv[++i] ?? true;
}
const url = (process.env.SUPABASE_URL ?? 'https://zpvbbbjmwsdnvzqkhokk.supabase.co').replace(/\/+$/, '');
const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
const id = String(args.id ?? '').trim().toUpperCase();
if (!key || !/^[A-Z0-9-]{4,40}$/.test(id)) {
  console.error('Pemakaian: SUPABASE_SERVICE_ROLE_KEY=... node scripts/provision.mjs --id HG-0001');
  process.exit(1);
}

const headers = { apikey: key, 'Content-Type': 'application/json' };
if (key.startsWith('eyJ')) headers.Authorization = `Bearer ${key}`; // kunci legacy (JWT)

const sha256 = (s) => createHash('sha256').update(s).digest('hex');
const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // tanpa 0/O/1/I
const claimCode = Array.from({ length: 8 }, () => alphabet[randomInt(alphabet.length)]).join('');
const secret = randomBytes(24).toString('hex');

const exists = await fetch(`${url}/rest/v1/hardware?id=eq.${encodeURIComponent(id)}&select=id`, { headers });
if (!exists.ok) { console.error('Gagal membaca database:', exists.status, await exists.text()); process.exit(1); }
if ((await exists.json()).length && !args.force) {
  console.error(`Hardware ${id} sudah ada. Tambahkan --force untuk membuat ulang secret & kode klaim.`);
  process.exit(1);
}

const res = await fetch(`${url}/rest/v1/hardware?on_conflict=id`, {
  method: 'POST',
  headers: { ...headers, Prefer: 'resolution=merge-duplicates,return=minimal' },
  body: JSON.stringify([{
    id, secret_hash: sha256(secret), claim_code_hash: sha256(claimCode), owner_id: null, claimed_at: null,
  }]),
});
if (!res.ok) { console.error('Gagal menyimpan:', res.status, await res.text()); process.exit(1); }

console.log('\nHardware terdaftar:');
console.log(`  ID          : ${id}`);
console.log(`  SECRET      : ${secret}        <- flash ke firmware, jangan dibagikan`);
console.log(`  KODE KLAIM  : ${claimCode.slice(0, 4)}-${claimCode.slice(4)}   <- cetak di stiker / QR`);
console.log('\nSecret & kode klaim hanya ditampilkan sekarang (di database hanya tersimpan hash-nya).\n');
