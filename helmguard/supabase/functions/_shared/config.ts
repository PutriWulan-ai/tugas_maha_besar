/** Konfigurasi backend. Dapat diubah lewat secret Edge Function (supabase secrets set ...). */
const g = globalThis as unknown as {
  Deno?: { env: { get(k: string): string | undefined } };
  process?: { env: Record<string, string | undefined> };
};
export const env = (k: string): string | undefined => g.Deno?.env.get(k) ?? g.process?.env[k];

/** Riwayat di aplikasi dicatat per 30 menit (bukan tiap lokasi masuk). */
export const HISTORY_BUCKET_MS = 30 * 60 * 1000;

/** Selama masih di luar radius & belum di-Abaikan, kirim ulang push tiap 5 menit. */
export const REALERT_MS = 5 * 60 * 1000;

export const MIN_RADIUS_M = 10;
export const MAX_RADIUS_M = 500;

/** Interval kirim lokasi yang disarankan ke hardware (detik). Rentang 1-10 menit. */
export const INTERVAL = { min: 60, near: 120, normal: 300, max: 600 };

export const CATEGORIES = ['kendaraan', 'perlengkapanKendaraan', 'elektronik', 'tas', 'lainnya'];

/** Simpan tiap lokasi mentah ke tabel `fixes` (default mati agar hemat). */
export const keepRawFixes = (): boolean => env('KEEP_RAW_FIXES') === 'true';
/** Nama tempat (reverse geocoding) hanya untuk snapshot 30 menit. */
export const geocodeEnabled = (): boolean => env('GEOCODE_ENABLED') !== 'false';
export const nominatimUrl = (): string => env('NOMINATIM_URL') ?? 'https://nominatim.openstreetmap.org';
