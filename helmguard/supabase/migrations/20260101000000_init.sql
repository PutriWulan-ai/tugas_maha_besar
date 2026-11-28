-- HelmGuard - skema Fase 1 (Supabase / Postgres)
-- Terapkan:  supabase db push      (atau tempel di Dashboard > SQL Editor)

-- =====================================================================
-- hardware: daftar perangkat GPS (diisi admin saat produksi). SERVER SAJA.
-- =====================================================================
create table public.hardware (
  id              text primary key check (id ~ '^[A-Z0-9-]{4,40}$'),
  secret_hash     text not null,                 -- sha256(secret) - secret diflash ke firmware
  claim_code_hash text,                          -- sha256(kode klaim di stiker)
  owner_id        uuid references auth.users(id) on delete set null,
  claimed_at      timestamptz,
  last_lat        double precision,              -- lokasi terakhir (sebelum diklaim)
  last_lng        double precision,
  last_battery    integer,
  last_at         timestamptz,
  created_at      timestamptz not null default now()
);

-- =====================================================================
-- devices: perangkat milik pengguna + status geofence terkini
-- =====================================================================
create table public.devices (
  id                   text primary key references public.hardware(id) on delete cascade,
  owner_id             uuid not null references auth.users(id) on delete cascade,
  name                 text not null,
  category             text not null check (category in
                         ('kendaraan','perlengkapanKendaraan','elektronik','tas','lainnya')),
  radius_m             integer not null check (radius_m between 10 and 500),
  alarm_enabled        boolean not null default true,
  anchor_lat           double precision not null,   -- titik pusat radius
  anchor_lng           double precision not null,
  lat                  double precision not null,   -- posisi terbaru
  lng                  double precision not null,
  battery              integer not null default 0,
  location             text not null default 'Titik awal pemantauan',
  outside              boolean not null default false,
  acknowledged         boolean not null default false,
  last_alert_at_ms     bigint not null default 0,
  last_snapshot_bucket bigint not null default -1,
  last_fix_ms          bigint not null default 0,
  last_seen            timestamptz,
  distance_m           real not null default 0,
  interval_sec         integer not null default 300,
  created_at           timestamptz not null default now()
);
create index devices_owner_idx on public.devices (owner_id);

-- =====================================================================
-- timeline: riwayat = snapshot per 30 menit + kejadian alarm
-- =====================================================================
create table public.timeline (
  id          bigint generated always as identity primary key,
  owner_id    uuid not null references auth.users(id) on delete cascade,
  device_id   text not null,
  device_name text not null,
  category    text not null,
  kind        text not null check (kind in ('normal','alert','safe')),
  place       text not null,
  at          timestamptz not null,
  lat         double precision,
  lng         double precision,
  distance_m  integer not null default 0,
  bucket      bigint,                         -- hanya untuk snapshot 30 menit
  constraint timeline_device_bucket_key unique (device_id, bucket)  -- NULL tidak bentrok -> event bebas
);
create index timeline_owner_at_idx on public.timeline (owner_id, at desc);

-- =====================================================================
-- push_tokens: token FCM tiap HP
-- =====================================================================
create table public.push_tokens (
  token      text primary key,
  user_id    uuid not null references auth.users(id) on delete cascade,
  platform   text,
  updated_at timestamptz not null default now()
);
create index push_tokens_user_idx on public.push_tokens (user_id);

-- =====================================================================
-- fixes: lokasi mentah (opsional; aktifkan secret KEEP_RAW_FIXES=true)
-- =====================================================================
create table public.fixes (
  id        bigint generated always as identity primary key,
  device_id text not null,
  at        timestamptz not null,
  lat       double precision not null,
  lng       double precision not null,
  battery   integer
);
create index fixes_device_at_idx on public.fixes (device_id, at desc);

-- =====================================================================
-- Keamanan: RLS aktif di semua tabel
-- =====================================================================
alter table public.hardware    enable row level security;  -- tanpa policy = hanya service_role
alter table public.fixes       enable row level security;  -- tanpa policy = hanya service_role
alter table public.devices     enable row level security;
alter table public.timeline    enable row level security;
alter table public.push_tokens enable row level security;

create policy devices_select_own on public.devices
  for select to authenticated using (owner_id = (select auth.uid()));
create policy timeline_select_own on public.timeline
  for select to authenticated using (owner_id = (select auth.uid()));
create policy push_tokens_select_own on public.push_tokens
  for select to authenticated using (user_id = (select auth.uid()));

-- Klien TIDAK boleh menulis: semua perubahan lewat Edge Function (service_role).
revoke all on public.hardware, public.fixes from anon, authenticated;
revoke all on public.devices, public.timeline, public.push_tokens from anon;
revoke insert, update, delete on public.devices, public.timeline, public.push_tokens from authenticated;

-- Token push: ditulis lewat RPC agar token bisa berpindah akun di HP yang sama.
create or replace function public.register_push_token(p_token text, p_platform text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not authenticated'; end if;
  insert into public.push_tokens (token, user_id, platform, updated_at)
  values (p_token, auth.uid(), p_platform, now())
  on conflict (token) do update
    set user_id = auth.uid(), platform = excluded.platform, updated_at = now();
end $$;

create or replace function public.unregister_push_token(p_token text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from public.push_tokens where token = p_token and user_id = auth.uid();
end $$;

revoke all on function public.register_push_token(text, text) from public, anon;
revoke all on function public.unregister_push_token(text) from public, anon;
grant execute on function public.register_push_token(text, text) to authenticated;
grant execute on function public.unregister_push_token(text) to authenticated;

-- =====================================================================
-- Realtime: aplikasi berlangganan perubahan devices & timeline
-- =====================================================================
alter publication supabase_realtime add table public.devices, public.timeline;

-- =====================================================================
-- (Opsional) retensi data dengan pg_cron: aktifkan ekstensi di Dashboard > Database > Extensions
-- select cron.schedule('hg-retention', '17 3 * * *', $$
--   delete from public.timeline where at < now() - interval '90 days';
--   delete from public.fixes    where at < now() - interval '7 days';
-- $$);
-- =====================================================================
