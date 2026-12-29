-- supabase/migrations/20261230_party_rooms_shared_project.sql
-- Watch Together and TV pairing live in the shared Sophie project, not in a
-- Supabase project of Zangetsu's own. The house rule there is one project, one
-- `public` schema, and an `app` column keeping the tenants apart —
-- `subscriptions`, `device_seats` and `device_installs` already read that way.
-- So these two tables carry the same column, defaulted to this app, and every
-- policy pins the tenant as well as the user: a row created by another app in
-- the project can never be read, joined or ended through Zangetsu's client.
--
-- Re-runnable: safe against a project that already has the 0001–0003 shape.

create table if not exists public.watch_rooms (
  code text primary key,                  -- 8-char room code
  app text not null default 'zangetsu',   -- tenant discriminator
  host_key text not null,                 -- host's user_key (auth.uid()::text)
  status text not null default 'live',
  content jsonb,                          -- current content descriptor
  host_pos_ms bigint not null default 0,
  host_rate double precision not null default 1.0,
  host_playing boolean not null default true,
  updated_at timestamptz not null default now()
);
create index if not exists idx_watch_rooms_app on public.watch_rooms(app);

create table if not exists public.tv_pairings (
  id uuid primary key default gen_random_uuid(),
  app text not null default 'zangetsu',
  code text not null,
  tv_secret text not null,                -- TV-generated; gates reads via pair-tv
  status text not null default 'pending', -- pending | approved | consumed
  device_name text not null default '',
  app_user_id text,
  app_secret text,
  tracker_blob text,
  expires_at bigint not null,
  created_at timestamptz not null default now()
);
create index if not exists idx_tv_pairings_code on public.tv_pairings(app, code);

alter table public.watch_rooms enable row level security;
alter table public.tv_pairings enable row level security;

-- watch_rooms: any signed-in user of this app can read (join by code) and
-- create; update/delete host-only. Joining writes nothing (Presence covers it).
drop policy if exists rooms_read on public.watch_rooms;
create policy rooms_read on public.watch_rooms
  for select using (app = 'zangetsu' and auth.role() = 'authenticated');
drop policy if exists rooms_create on public.watch_rooms;
create policy rooms_create on public.watch_rooms
  for insert with check (app = 'zangetsu' and host_key = auth.uid()::text);
drop policy if exists rooms_host_update on public.watch_rooms;
create policy rooms_host_update on public.watch_rooms
  for update using (app = 'zangetsu' and host_key = auth.uid()::text)
  with check (app = 'zangetsu' and host_key = auth.uid()::text);
drop policy if exists rooms_host_delete on public.watch_rooms;
create policy rooms_host_delete on public.watch_rooms
  for delete using (app = 'zangetsu' and host_key = auth.uid()::text);

-- tv_pairings: clients may ONLY insert a pending row (a TV registering). The
-- TV learns approval and the login secret through the pair-tv function, which
-- runs with the service role and returns app_secret only to the holder of the
-- matching tv_secret — so no client can read another device's secrets.
drop policy if exists pairings_insert on public.tv_pairings;
create policy pairings_insert on public.tv_pairings
  for insert with check (app = 'zangetsu' and status = 'pending');

-- Realtime: the party channel binds Postgres changes on watch_rooms, and a
-- table missing from the publication takes the whole channel down with it.
-- Created only when absent — the publication is shared with the rest of the
-- project.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'watch_rooms'
  ) then
    alter publication supabase_realtime add table public.watch_rooms;
  end if;
end
$$;

alter table public.watch_rooms replica identity full;
