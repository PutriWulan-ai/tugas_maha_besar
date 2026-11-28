import { geocodeEnabled, nominatimUrl } from './config.ts';

const cache = new Map<string, string>();

/**
 * Nama tempat dari koordinat (OpenStreetMap Nominatim). Hanya dipanggil untuk snapshot
 * 30 menit, jadi beban kecil. Kebijakan Nominatim: maks 1 req/detik + User-Agent jelas;
 * untuk armada besar gunakan instance sendiri (secret NOMINATIM_URL).
 */
export async function reverseGeocode(lat: number, lng: number): Promise<string | null> {
  if (!geocodeEnabled()) return null;
  const key = `${lat.toFixed(4)},${lng.toFixed(4)}`;
  const hit = cache.get(key);
  if (hit) return hit;
  try {
    const url = `${nominatimUrl()}/reverse?format=jsonv2&zoom=18&accept-language=id&lat=${lat}&lon=${lng}`;
    const res = await fetch(url, {
      headers: { 'User-Agent': 'HelmGuard/1.0 (backend reverse geocoder)' },
      signal: AbortSignal.timeout(2500),
    });
    if (!res.ok) return null;
    // deno-lint-ignore no-explicit-any
    const j = (await res.json()) as any;
    const a = j.address ?? {};
    const label: string | null =
      j.name || a.amenity || a.shop || a.building || a.road || a.suburb || a.village ||
      (j.display_name ? String(j.display_name).split(',').slice(0, 2).join(',').trim() : null);
    if (label) {
      if (cache.size > 500) cache.clear();
      cache.set(key, label);
    }
    return label;
  } catch {
    return null;
  }
}
