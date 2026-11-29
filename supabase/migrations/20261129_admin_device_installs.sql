-- =============================================================================
-- Admin device list: show how many installs each fingerprint has seen.
-- Target: Sophie project (ref lmjeickcvynwqsvustwq)
--
-- device_installs is populated by identify_device from the per-install id in
-- secure storage. The count is all-time, so a phone that was reinstalled (new
-- install id, same fingerprint) shows up as more than one install. A clone
-- that copied the fingerprint but has its own install id also increments it.
-- =============================================================================

drop function if exists public.admin_devices(text);

create function public.admin_devices(p_passcode text)
returns table (
  fingerprint text,
  platform text,
  plan text,
  promo text,
  percent_off int,
  paid_cents int,
  status text,
  renews_at timestamptz,
  watch int,
  last_seen_at timestamptz,
  seat_owner text,
  seats int,
  blocked boolean,
  admin_note text,
  install_count int
)
language plpgsql security definer set search_path = public as $$
begin
  if not public.admin_check(p_passcode) then raise exception 'unauthorized'; end if;

  return query
  select d.fingerprint,
         d.platform,
         pl.label,
         r.code,
         coalesce(r.percent_off, 0),
         coalesce(pl.price_usd_cents, 0),
         case when d.blocked then 'blocked' else coalesce(s.status, 'inactive') end,
         s.current_period_end,
         coalesce(w.titles, 0),
         d.last_seen_at,
         seat.owner_fingerprint,
         1 + (
           select count(*)::int from public.device_seats ds
           where ds.owner_fingerprint = coalesce(seat.owner_fingerprint, d.fingerprint)
         ),
         d.blocked,
         d.admin_note,
         (
           select count(distinct di.install_id)::int
           from public.device_installs di
           where di.fingerprint = d.fingerprint
         )
  from public.devices d
  left join public.device_seats seat on seat.fingerprint = d.fingerprint
  left join lateral (
    select s2.* from public.subscriptions s2
    join public.devices ed on ed.fingerprint = coalesce(seat.owner_fingerprint, d.fingerprint)
    where s2.subscriber_session_id = ed.session_id
    order by s2.started_at desc limit 1
  ) s on true
  left join public.subscription_plans pl on pl.key = s.plan_key
  left join lateral (
    select pc.code, pr.percent_off
    from public.promo_redemptions pr
    join public.promo_codes pc on pc.id = pr.promo_id
    where pr.fingerprint = d.fingerprint
    order by pr.created_at desc limit 1
  ) r on true
  left join public.device_watch_stats w on w.fingerprint = d.fingerprint
  order by d.last_seen_at desc;
end $$;

grant execute on function public.admin_devices(text) to anon, authenticated;
