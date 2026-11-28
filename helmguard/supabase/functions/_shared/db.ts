import { createClient } from 'npm:@supabase/supabase-js@2';
import type { SupabaseClient } from 'npm:@supabase/supabase-js@2';
import { ApiError } from './http.ts';

export type Sb = SupabaseClient;

const url = () => Deno.env.get('SUPABASE_URL')!;

/** Klien service-role: melewati RLS. HANYA di server, jangan pernah dikirim ke aplikasi. */
export function admin(): Sb {
  return createClient(url(), Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

/** Pengguna yang sedang login (dari header Authorization). */
export async function authUser(req: Request): Promise<{ id: string; email?: string }> {
  const header = req.headers.get('Authorization') ?? '';
  const client = createClient(url(), Deno.env.get('SUPABASE_ANON_KEY')!, {
    global: { headers: { Authorization: header } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) throw new ApiError(401, 'Silakan masuk terlebih dahulu.');
  return { id: data.user.id, email: data.user.email };
}
