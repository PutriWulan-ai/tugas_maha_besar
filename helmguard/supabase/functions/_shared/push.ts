import type { SupabaseClient } from 'npm:@supabase/supabase-js@2';
import { env } from './config.ts';

/**
 * Push notification via Firebase Cloud Messaging (HTTP v1).
 * Supabase tidak punya layanan push, jadi FCM dipakai HANYA untuk mengirim notifikasi
 * (proyek Firebase gratis; tidak perlu paket Blaze). Aktifkan dengan:
 *   supabase secrets set FCM_SERVICE_ACCOUNT="$(cat service-account.json)"
 * Tanpa secret ini push dilewati (alarm di dalam aplikasi tetap berjalan).
 */
export interface ServiceAccount {
  client_email: string;
  private_key: string;
  project_id: string;
}

export function b64url(input: ArrayBuffer | string): string {
  const bytes = typeof input === 'string' ? new TextEncoder().encode(input) : new Uint8Array(input);
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replaceAll('+', '-').replaceAll('/', '_').replace(/=+$/, '');
}

function pemToDer(pem: string): ArrayBuffer {
  const b64 = pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out.buffer;
}

/** JWT (RS256) untuk menukar service account dengan access token Google. */
export async function buildJwt(sa: ServiceAccount, nowSec: number): Promise<string> {
  const header = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = b64url(
    JSON.stringify({
      iss: sa.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: nowSec,
      exp: nowSec + 3600,
    }),
  );
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToDer(sa.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(`${header}.${claims}`));
  return `${header}.${claims}.${b64url(sig)}`;
}

let cached: { token: string; expMs: number } | null = null;

async function accessToken(sa: ServiceAccount): Promise<string> {
  if (cached && cached.expMs - 60_000 > Date.now()) return cached.token;
  const jwt = await buildJwt(sa, Math.floor(Date.now() / 1000));
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: jwt }),
  });
  if (!res.ok) throw new Error(`Token FCM gagal: ${res.status}`);
  const j = await res.json();
  cached = { token: j.access_token as string, expMs: Date.now() + Number(j.expires_in ?? 3600) * 1000 };
  return cached.token;
}

/** Kirim push (prioritas tinggi) ke semua HP milik pengguna. */
export async function pushToUser(
  sb: SupabaseClient,
  uid: string,
  title: string,
  body: string,
  data: Record<string, string>,
): Promise<void> {
  const raw = env('FCM_SERVICE_ACCOUNT');
  if (!raw) {
    console.log('FCM_SERVICE_ACCOUNT belum di-set: push dilewati');
    return;
  }
  const sa = JSON.parse(raw) as ServiceAccount;
  const { data: rows } = await sb.from('push_tokens').select('token').eq('user_id', uid);
  const tokens: string[] = (rows ?? []).map((r: { token: string }) => r.token);
  if (tokens.length === 0) return;

  const at = await accessToken(sa);
  const stale: string[] = [];
  await Promise.all(
    tokens.map(async (token) => {
      const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${at}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          message: {
            token,
            notification: { title, body },
            data,
            android: {
              priority: 'HIGH',
              notification: {
                channel_id: 'helm_alarm',
                sound: 'default',
                default_vibrate_timings: true,
                notification_priority: 'PRIORITY_MAX',
                visibility: 'PUBLIC',
              },
            },
            apns: { headers: { 'apns-priority': '10' }, payload: { aps: { sound: 'default' } } },
          },
        }),
      });
      if (res.status === 404 || res.status === 400) {
        const t = await res.text();
        if (t.includes('UNREGISTERED') || t.includes('INVALID_ARGUMENT')) stale.push(token);
      } else if (!res.ok) {
        console.error('FCM gagal', res.status);
      }
    }),
  );
  if (stale.length) await sb.from('push_tokens').delete().in('token', stale);
}
