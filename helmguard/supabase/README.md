# HelmGuard Backend — Fase 1 (Supabase)

Proyek: `https://zpvbbbjmwsdnvzqkhokk.supabase.co` · Postgres + Auth + Realtime + Edge Functions (Deno/TypeScript).
Hardware GPS 4G/LTE mengirim lokasi ke server; **server menghitung geofence** dan mengirim push ke HP meski
aplikasi tertutup. Aplikasi hanya menampilkan data dan membunyikan alarm lokal saat berada di foreground.

```
Hardware 4G ──HTTPS──► Edge Function `ingest` ──► Postgres (devices, timeline)
                            │ geofence (decide)        │ Realtime
                            └─► FCM push ──► HP        ▼
Aplikasi Flutter ──► Edge Function `device-api` (cari/klaim/radius/alarm/abaikan/aman/hapus)
                 ◄── Realtime (devices, timeline) ── dilindungi RLS
```
> Supabase tidak punya layanan push, jadi notifikasi memakai **FCM** (proyek Firebase gratis, tanpa paket Blaze).
> Data & login tetap sepenuhnya di Supabase.

## Struktur
```
supabase/
  config.toml                      ingest tanpa JWT (hardware), device-api dengan JWT
  migrations/…_init.sql            tabel + RLS + realtime + RPC token push
  functions/_shared/               geofence.ts (logika inti), push.ts (FCM), geocode.ts, db.ts, …
  functions/ingest/                endpoint hardware
  functions/device-api/            API untuk aplikasi (lookup|claim|update|ack|safe|remove)
  scripts/provision.mjs            daftarkan hardware (secret + kode klaim)
  scripts/simulate.mjs             simulator hardware
  HARDWARE_PROTOCOL.md             spesifikasi untuk tim firmware (interval 1-10 menit)
```

## Setup (sekali)
1. **CLI**: `npm i -g supabase` (atau `npx supabase …`) → `supabase login`.
2. **Hubungkan proyek** (dari folder yang berisi `supabase/`):
   `supabase link --project-ref zpvbbbjmwsdnvzqkhokk`
3. **Database**: `supabase db push` (atau tempel `migrations/…_init.sql` ke Dashboard → SQL Editor).
4. **Deploy fungsi**:
   `supabase functions deploy ingest --no-verify-jwt` dan `supabase functions deploy device-api`
5. **Auth** (Dashboard → Authentication → Sign In / Providers → Email): matikan **Confirm email** selama uji coba
   (jika aktif, pendaftaran butuh klik tautan di email).
6. **Kunci API** (Dashboard → Project Settings → API Keys):
   - **anon / publishable key** → dipakai aplikasi (aman, dilindungi RLS).
   - **service_role / secret key** → HANYA untuk skrip admin di komputermu. **Jangan** taruh di aplikasi, Git, atau chat.
7. **Daftarkan hardware**:
   `SUPABASE_SERVICE_ROLE_KEY=<service_role> node scripts/provision.mjs --id HG-0001` → catat SECRET & KODE KLAIM.

## Jalankan aplikasi
```bash
flutter run --dart-define=SUPABASE_ANON_KEY=<anon/publishable key>
```
Daftar akun → Perangkat → Tambah → ID `HG-0001` + kode klaim → atur radius → Mulai Pantau.
(Tanpa `SUPABASE_ANON_KEY` aplikasi memakai data simulasi.)

## Uji alarm dengan simulator
```bash
node scripts/simulate.mjs --id HG-0001 --secret <SECRET> --count 2 --tick 2      # hardware belum diklaim: simpan lokasi saja
# setelah diklaim di aplikasi:
node scripts/simulate.mjs --id HG-0001 --secret <SECRET> --scenario leave --radius 50 --tick 3
```
Alarm di aplikasi berbunyi saat `outside` berubah lewat Realtime; push FCM menyusul jika sudah dikonfigurasi.

## Push notification (opsional, saat aplikasi tertutup)
1. console.firebase.google.com → buat proyek → tambahkan app Android/iOS.
2. Di folder Flutter: `dart pub global activate flutterfire_cli && flutterfire configure` (menimpa `lib/firebase_options.dart`).
3. Firebase → Project settings → Service accounts → **Generate new private key** (file JSON).
4. `supabase secrets set FCM_SERVICE_ACCOUNT="$(cat service-account.json)"`
5. Android: tambahkan `<meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="helm_alarm"/>`.
Tanpa langkah ini push dilewati dengan log; sisanya tetap berjalan.

Secret opsional lain: `KEEP_RAW_FIXES=true` (simpan tiap lokasi ke tabel `fixes`), `GEOCODE_ENABLED=false`, `NOMINATIM_URL`.

## Model data
| Tabel | Isi | Akses klien |
|---|---|---|
| `hardware` | `secret_hash`, `claim_code_hash`, `owner_id`, lokasi terakhir | tidak ada (server saja) |
| `devices` | status perangkat: radius, alarm, titik pusat, posisi, `outside`, `acknowledged`, … | baca (pemilik), Realtime |
| `timeline` | riwayat: snapshot **per 30 menit** + kejadian alarm (`kind`: normal/alert/safe) | baca (pemilik), Realtime |
| `push_tokens` | token FCM | baca (pemilik); tulis via RPC `register_push_token` |
| `fixes` | lokasi mentah (opsional) | tidak ada |

Semua perubahan (klaim, radius, alarm, ack, aman, hapus) lewat Edge Function `device-api`; klien tidak bisa menulis tabel.

## Aturan geofence (`_shared/geofence.ts`)
- **Keluar** bila jarak > radius + margin (margin = akurasi GPS `acc`, 3-30 m). **Kembali** bila jarak ≤ radius − margin (histeresis).
- Alarm **hanya saat status berubah** (dalam → luar), bukan tiap lokasi. Selama masih di luar & belum "Abaikan": push diulang tiap 5 menit.
- Alarm dinonaktifkan → status tetap dihitung tetapi **tidak ada event dan tidak ada push**. Jika dinyalakan saat helm sudah di luar, push langsung dikirim.
- **Riwayat 30 menit**: satu snapshot per jendela 30 menit (unik `(device_id, bucket)`, idempoten) + kejadian alarm. Nama tempat dari OSM Nominatim.
- Penulisan memakai *compare-and-set* pada `last_fix_ms`, sehingga dua kiriman bersamaan tidak saling menimpa.

## Keamanan
- ID hardware saja tidak cukup: klaim butuh **kode klaim** (hash di server); 1 hardware hanya dimiliki 1 akun (klaim atomik).
- Secret hardware disimpan sebagai hash SHA-256, dibandingkan waktu-konstan; respons 401 seragam.
- `lookup` memberi respons seragam untuk ID salah/kode salah agar ID tidak bisa dienumerasi.
- RLS aktif di semua tabel; `anon` tidak punya akses. Lokasi = data pribadi: atur masa simpan & kebijakan privasi (UU PDP).

## Catatan paket Supabase
- Proyek **Free dijeda otomatis** setelah ±1 minggu tanpa aktivitas dan ada batas invokasi Edge Function (≈500 ribu/bulan).
  Interval 5 menit ≈ 8.600 invokasi/perangkat/bulan, jadi Free cukup untuk uji coba (±50 perangkat). Untuk produksi (pelacakan 24/7) gunakan **Pro**.
- Retensi data: lihat blok `pg_cron` (dikomentari) di akhir migrasi.

## Tes
- `node --test functions/_shared/*.test.ts` (Node ≥ 22.18) atau `deno test functions/_shared/` — 13 tes (geofence, interval, riwayat 30 menit, JWT FCM, util).
- **Sudah diuji:** unit test logika, type-check Edge Function terhadap `supabase-js`, dan migrasi SQL + RLS di Postgres sungguhan (dengan stub skema Supabase).
- **Belum diuji:** deploy nyata ke proyekmu (Edge Function, Realtime, FCM) — jalankan langkah Setup lalu simulator di atas.

## Batasan Fase 1 / lanjutan
- Push saat aplikasi tertutup = notifikasi sistem (bunyi sekali + getar). Sirine berulang terus-menerus butuh implementasi native (Fase 2/3).
- Stream Realtime hanya mendukung satu filter, jadi periode riwayat disaring di aplikasi (maks 400 entri terbaru).
- Belum ada: berbagi akses keluarga, banyak titik aman, rate-limit per akun, peringatan baterai lemah.
