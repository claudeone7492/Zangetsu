-- =============================================================================
-- Device identity hardening: per-install rows + network binding
-- Target: Sophie project (ref lmjeickcvynwqsvustwq)
--
-- A fingerprint is the subscription key and is derived from the platform's
-- stable id. Android backup and OEM phone-clone tools can copy the app's Hive
-- box, so the client now re-derives the fingerprint from the current stable id
-- on every launch. This migration adds the server-side evidence needed to
-- notice a copied fingerprint:
--
--   * stable_id_hash binds a fingerprint to the platform id that first used it.
--   * install_id is a random per-install secret from secure storage. Clones get
--     a new one because the Android Keystore key is not copied.
--   * network_hash combines the client's local-interface hash with the public
--     IP/country PostgREST saw for the request.
--   * device_installs records every install seen for a fingerprint, so the
--     admin console can count installs and spot concurrent use.
--
-- The entitlement gate stays fingerprint-based. A conflicting install is
-- refused; the original install (older first_seen_at) keeps working.
-- =============================================================================

alter table public.user_profiles
  add column if not exists stable_id_hash     text,
  add column if not exists last_install_id    text,
  add column if not exists last_network_hash  text,
  add column if not exists last_ip            text,
  add column if not exists last_country       text;

alter table public.devices
  add column if not exists stable_id_hash     text,
  add column if not exists last_install_id    text,
  add column if not exists last_network_hash  text,
  add column if not exists last_ip            text,
  add column if not exists last_country       text;

create table if not exists public.device_installs (
  install_id     text primary key,
  fingerprint    text not null,
  stable_id_hash text,
  network_hash   text,
  ip             text,
  country        text,
  platform       text,
  device_model   text,
  app_version    text,
  first_seen_at  timestamptz not null default now(),
  last_seen_at   timestamptz not null default now()
);

create index if not exists device_installs_fingerprint_seen_idx
  on public.device_installs (fingerprint, last_seen_at desc);

create index if not exists device_installs_fingerprint_network_idx
  on public.device_installs (fingerprint, network_hash)
  where network_hash is not null;

alter table public.device_installs enable row level security;
revoke all on public.device_installs from anon, authenticated;

drop function if exists public.identify_device(text, text, text, text);
drop function if exists public.identify_device(text, text, text, text, text);
drop function if exists public.identify_device(text, text, text, text, text, text);
drop function if exists public.identify_device(text, text, text, text, text, text, text);

create function public.identify_device(
  p_fingerprint   text,
  p_platform      text default null,
  p_model         text default null,
  p_version       text default null,
  p_stable_id_hash text default null,
  p_install_id    text default null,
  p_network_hash  text default null
) returns table (
  session_id          uuid,
  is_new              boolean,
  trial_used          boolean,
  plan_key            text,
  status              text,
  period_end          timestamptz,
  entitled            boolean,
  show_paywall        boolean,
  trial_available     boolean,
  days_left           int,
  is_trial            boolean,
  server_now          timestamptz,
  device_mismatch     boolean,
  concurrent_installs boolean,
  network_mismatch    boolean,
  install_count       int
)
language plpgsql security definer set search_path = public as $$
declare
  v_session            uuid;
  v_existed            boolean;
  v_bound_stable       text;
  v_device_mismatch    boolean := false;
  v_concurrent         boolean := false;
  v_network_mismatch   boolean := false;
  v_install_count      int := 0;
  v_headers            jsonb := '{}'::jsonb;
  v_ip                 text;
  v_country            text;
  v_public_net         text;
  v_network_hash       text;
  v_install_first_seen timestamptz;
begin
  if p_fingerprint is null or length(p_fingerprint) < 8 then
    raise exception 'invalid fingerprint';
  end if;

  begin
    v_headers := coalesce(
      nullif(current_setting('request.headers', true), '')::jsonb,
      '{}'::jsonb
    );
  exception when others then
    v_headers := '{}'::jsonb;
  end;

  v_ip := coalesce(
    nullif(v_headers->>'cf-connecting-ip', ''),
    nullif(v_headers->>'x-real-ip', ''),
    nullif(split_part(coalesce(v_headers->>'x-forwarded-for', ''), ',', 1), '')
  );
  v_ip := nullif(trim(coalesce(v_ip, '')), '');
  v_country := coalesce(
    nullif(v_headers->>'cf-ipcountry', ''),
    nullif(v_headers->>'x-vercel-ip-country', ''),
    nullif(v_headers->>'x-country-code', '')
  );

  if v_ip is not null or v_country is not null then
    v_public_net := md5(coalesce(v_ip, '') || '|' || coalesce(v_country, ''));
  end if;

  if p_network_hash is not null or v_public_net is not null then
    v_network_hash := md5(
      coalesce(p_network_hash, '') || '|' || coalesce(v_public_net, '')
    );
  end if;

  select up.session_id, up.stable_id_hash
    into v_session, v_bound_stable
  from public.user_profiles up
  where up.device_fingerprint = p_fingerprint;

  v_existed := v_session is not null;

  if v_existed
     and v_bound_stable is not null
     and p_stable_id_hash is not null
     and v_bound_stable <> p_stable_id_hash then
    v_device_mismatch := true;
  end if;

  if p_install_id is not null and length(p_install_id) >= 8 then
    select di.first_seen_at
      into v_install_first_seen
    from public.device_installs di
    where di.install_id = p_install_id;

    -- Another install of this fingerprint was active in the last 10 minutes.
    select exists (
      select 1
      from public.device_installs di
      where di.fingerprint = p_fingerprint
        and di.install_id <> p_install_id
        and di.last_seen_at > now() - interval '10 minutes'
    ) into v_concurrent;

    -- That other install was on a different network. Only the newer install
    -- is refused; the original install (older first_seen_at) keeps access.
    select exists (
      select 1
      from public.device_installs di
      where di.fingerprint = p_fingerprint
        and di.install_id <> p_install_id
        and di.last_seen_at > now() - interval '10 minutes'
        and di.network_hash is not null
        and v_network_hash is not null
        and di.network_hash <> v_network_hash
        and di.first_seen_at < coalesce(v_install_first_seen, now())
    ) into v_network_mismatch;

    insert into public.device_installs (
      install_id, fingerprint, stable_id_hash, network_hash, ip, country,
      platform, device_model, app_version
    ) values (
      p_install_id, p_fingerprint, p_stable_id_hash, v_network_hash, v_ip,
      v_country, p_platform, p_model, p_version
    )
    on conflict (install_id) do update set
      fingerprint    = excluded.fingerprint,
      stable_id_hash = coalesce(device_installs.stable_id_hash, excluded.stable_id_hash),
      network_hash   = coalesce(excluded.network_hash, device_installs.network_hash),
      ip             = coalesce(excluded.ip, device_installs.ip),
      country        = coalesce(excluded.country, device_installs.country),
      platform       = coalesce(excluded.platform, device_installs.platform),
      device_model   = coalesce(excluded.device_model, device_installs.device_model),
      app_version    = coalesce(excluded.app_version, device_installs.app_version),
      last_seen_at   = now();

    select count(distinct di.install_id)
      into v_install_count
    from public.device_installs di
    where di.fingerprint = p_fingerprint;
  end if;

  if not v_existed then
    v_session := gen_random_uuid();
    insert into public.user_profiles (
      session_id, device_fingerprint, platform, app_version, device_model,
      display_name, stable_id_hash, last_install_id, last_network_hash,
      last_ip, last_country
    ) values (
      v_session, p_fingerprint, p_platform, p_version, p_model, 'Guest',
      p_stable_id_hash, p_install_id, v_network_hash, v_ip, v_country
    );
  elsif not v_device_mismatch then
    update public.user_profiles set
      platform          = coalesce(p_platform, platform),
      app_version       = coalesce(p_version, app_version),
      device_model      = coalesce(p_model, device_model),
      stable_id_hash    = coalesce(stable_id_hash, p_stable_id_hash),
      last_install_id   = coalesce(p_install_id, last_install_id),
      last_network_hash = coalesce(v_network_hash, last_network_hash),
      last_ip           = coalesce(v_ip, last_ip),
      last_country      = coalesce(v_country, last_country),
      last_seen_at      = now()
    where user_profiles.session_id = v_session;
  end if;

  if not v_device_mismatch then
    insert into public.devices (
      fingerprint, session_id, platform, device_model, app_version,
      stable_id_hash, last_install_id, last_network_hash, last_ip, last_country
    ) values (
      p_fingerprint, v_session, p_platform, p_model, p_version,
      p_stable_id_hash, p_install_id, v_network_hash, v_ip, v_country
    )
    on conflict (fingerprint) do update set
      session_id        = excluded.session_id,
      platform          = coalesce(excluded.platform, devices.platform),
      device_model      = coalesce(excluded.device_model, devices.device_model),
      app_version       = coalesce(excluded.app_version, devices.app_version),
      stable_id_hash    = coalesce(devices.stable_id_hash, excluded.stable_id_hash),
      last_install_id   = coalesce(excluded.last_install_id, devices.last_install_id),
      last_network_hash = coalesce(excluded.last_network_hash, devices.last_network_hash),
      last_ip           = coalesce(excluded.last_ip, devices.last_ip),
      last_country      = coalesce(excluded.last_country, devices.last_country),
      last_seen_at      = now();
  end if;

  return query
  select v_session,
         not v_existed,
         e.trial_used,
         e.plan_key,
         e.status,
         e.period_end,
         case when v_device_mismatch or v_network_mismatch then false else e.entitled end,
         case when v_device_mismatch or v_network_mismatch then true else e.show_paywall end,
         case when v_device_mismatch or v_network_mismatch then false else e.trial_available end,
         case when v_device_mismatch or v_network_mismatch then 0 else e.days_left end,
         e.is_trial,
         e.server_now,
         v_device_mismatch,
         v_concurrent,
         v_network_mismatch,
         v_install_count
  from public.device_entitlement(p_fingerprint) e;
end $$;

revoke all on function public.identify_device(text, text, text, text, text, text, text)
  from public;
grant execute on function public.identify_device(text, text, text, text, text, text, text)
  to anon, authenticated;
