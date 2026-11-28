# Protokol hardware GPS (4G/LTE) → server

## Kirim lokasi
```
POST https://zpvbbbjmwsdnvzqkhokk.supabase.co/functions/v1/ingest
Authorization: Bearer <SECRET perangkat>
Content-Type: application/json

{"id":"HG-0001","lat":-7.747800,"lng":110.362000,"battery":85,"acc":8,"moving":false,"ts":1767225600}
```
| Field | Wajib | Keterangan |
|---|---|---|
| `id` | ya | ID hardware (huruf besar/angka/strip, 4-40 karakter) |
| `lat`, `lng` | ya | Derajat desimal (6 digit cukup) |
| `battery` | tidak | 0-100 (%) |
| `acc` | tidak | Perkiraan akurasi GPS (meter), mis. HDOP × 5. Server memakainya sebagai margin 3-30 m agar noise GPS tidak memicu alarm palsu |
| `moving` | tidak | `true` jika sensor gerak (accelerometer) mendeteksi helm bergerak |
| `ts` | tidak | Waktu fix (detik epoch UTC). **Kirim hanya jika jam perangkat valid** (waktu dari GNSS/NTP); jika tidak, hilangkan dan server memakai waktu terima |

Respons `200`:
```json
{"ok":true,"claimed":true,"outside":false,"distanceM":12,"nextIntervalSec":300}
```
- `nextIntervalSec` = **interval kirim berikutnya yang disarankan server** (60-600 detik). Firmware sebaiknya mengikutinya.
- `401` = ID/secret salah. `400` = payload tidak valid. Selain `2xx`: coba lagi dengan backoff.
- Fix dengan `ts` ≤ fix terakhir yang sudah diterima diabaikan (`"stale":true`).

## Rekomendasi interval (rentang 1-10 menit)
Server menghitung ulang interval di setiap respons:

| Kondisi | Interval | Alasan |
|---|---|---|
| Parkir, di dalam radius (normal) | **5 menit** | Keseimbangan deteksi vs baterai/data |
| `moving=true` (sensor gerak) | **1 menit** | Pencurian berarti helm bergerak: lacak rapat |
| Di luar radius (alarm aktif) | **1 menit** | Pelacakan aktif saat kejadian |
| Mendekati batas (>70% radius) | **2 menit** | Antisipasi keluar radius |
| Alarm dinonaktifkan pengguna | **10 menit** | Tidak ada yang perlu dipantau; hemat baterai |
| Baterai ≤ 20% | **10 menit** (2 menit jika sedang alarm) | Perpanjang umur baterai |

Perilaku firmware yang disarankan:
1. **Mulai dengan 5 menit**, lalu ikuti `nextIntervalSec`.
2. **Bangunkan dari tidur saat bergerak** (interrupt accelerometer): kirim segera dengan `moving=true`. Tanpa ini keterlambatan deteksi bisa selama satu interval penuh.
3. Gunakan **power saving** modem (PSM/eDRX pada LTE-M/NB-IoT, atau deep sleep antar kiriman pada Cat-1) dan matikan GNSS di antara pengiriman.
4. **Buffer saat offline**: saat online kirim fix paling baru (fix lama berstempel waktu sebelum fix terakhir di server akan diabaikan).
5. Selalu HTTPS (TLS). Simpan SECRET di memori aman; jangan di-hardcode di kode sumber publik.

## Keterlambatan alarm
Alarm paling cepat = interval kirim + waktu proses (±1-3 detik). Saat parkir (5 menit), helm yang digeser perlahan bisa terdeteksi sampai ±5 menit kemudian, tetapi helm yang dibawa pergi memicu `moving=true` sehingga lokasi berikutnya masuk dalam ±1 menit.
