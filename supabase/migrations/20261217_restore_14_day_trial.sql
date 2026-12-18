-- Restore the 14-day free trial that 20261126_remove_trials_price_75 dropped.
--
-- That migration expired every trial, set every plan's trial_days to 0 and
-- dropped both trial RPCs. The app was since put back on the trial paywall, so
-- without this it offers a button that calls a function which does not exist.
--
-- Deliberately does not touch price_usd_cents: the $0.75 price is a decision
-- that stands. Only the trial comes back.

-- 1. Fourteen days on every active plan.
update subscription_plans
set trial_days = 14
where active;

-- 2. The trial RPCs, restored verbatim from 20261123_trial_lifetime_countdown.
create or replace function public.start_trial(
  p_fingerprint text,
  p_plan        text
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_plan     subscription_plans%rowtype;
  v_session  uuid;
  v_sub_id   uuid;
  v_used     timestamptz;
  v_claimed  timestamptz;
  v_blocked  boolean := false;
  v_existing subscriptions%rowtype;
begin
  if p_fingerprint is null or length(p_fingerprint) < 8 then
    raise exception 'invalid fingerprint';
  end if;

  select * into v_plan
  from subscription_plans
  where key = p_plan and active;
  if not found then raise exception 'unknown plan %', p_plan; end if;
  if v_plan.trial_days <= 0 then
    raise exception 'plan % has no trial', p_plan;
  end if;

  insert into devices (fingerprint)
  values (p_fingerprint)
  on conflict (fingerprint) do nothing;

  select session_id, trial_used_at, blocked
    into v_session, v_used, v_blocked
  from devices
  where fingerprint = p_fingerprint
  for update;

  select claimed_at into v_claimed
  from trial_claims
  where fingerprint = p_fingerprint;

  if v_blocked then raise exception 'device blocked'; end if;
  if v_used is not null or v_claimed is not null then return null; end if;

  if v_session is null then
    select session_id into v_session
    from user_profiles
    where device_fingerprint = p_fingerprint;

    if v_session is null then
      v_session := gen_random_uuid();
      insert into user_profiles (session_id, device_fingerprint, display_name)
      values (v_session, p_fingerprint, 'Guest');
    end if;

    update devices
       set session_id = v_session
     where fingerprint = p_fingerprint;
  end if;

  select * into v_existing
  from subscriptions
  where subscriber_session_id = v_session
  order by started_at desc
  limit 1;

  if found
     and v_existing.status in ('active', 'grace')
     and now() <= v_existing.current_period_end then
    return null;
  end if;

  insert into trial_claims (fingerprint, claimed_at)
  values (p_fingerprint, now())
  on conflict (fingerprint) do nothing;

  insert into subscriptions
    (subscriber_session_id, plan_key, entitlement, status,
     current_period_start, current_period_end, auto_renew, is_trial)
  values
    (v_session, p_plan, v_plan.entitlement, 'active',
     now(), now() + make_interval(days => v_plan.trial_days), false, true)
  on conflict (subscriber_session_id, plan_key) do update
    set status = 'active',
        auto_renew = false,
        is_trial = true,
        current_period_start = now(),
        current_period_end = excluded.current_period_end,
        cancelled_at = null,
        expired_at = null,
        updated_at = now()
  returning id into v_sub_id;

  update devices
     set trial_used_at = now()
   where fingerprint = p_fingerprint;

  return v_sub_id;
end $$;

create or replace function public.admin_refresh_trial(
  p_passcode    text,
  p_fingerprint text,
  p_days        int default 14
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_session uuid;
  v_plan    subscription_plans%rowtype;
  v_end     timestamptz;
  v_sub_id  uuid;
begin
  if not admin_check(p_passcode) then
    raise exception 'unauthorized';
  end if;
  if p_days is null or p_days < 1 or p_days > 365 then
    return jsonb_build_object('ok', false, 'error', 'invalid_days');
  end if;

  select session_id into v_session
  from devices
  where fingerprint = p_fingerprint;

  if v_session is null then
    return jsonb_build_object('ok', false, 'error', 'unknown_device');
  end if;

  select * into v_plan
  from subscription_plans
  where key = 'stream_standard' and active;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'unknown_plan');
  end if;

  v_end := now() + make_interval(days => p_days);

  insert into trial_claims (fingerprint, claimed_at)
  values (p_fingerprint, now())
  on conflict (fingerprint) do nothing;

  insert into subscriptions
    (subscriber_session_id, plan_key, entitlement, status,
     current_period_start, current_period_end, auto_renew, is_trial)
  values
    (v_session, 'stream_standard', v_plan.entitlement, 'active',
     now(), v_end, false, true)
  on conflict (subscriber_session_id, plan_key) do update
    set status = 'active',
        auto_renew = false,
        is_trial = true,
        current_period_start = now(),
        current_period_end = greatest(
          subscriptions.current_period_end,
          excluded.current_period_end
        ),
        cancelled_at = null,
        expired_at = null,
        updated_at = now()
  returning id, current_period_end into v_sub_id, v_end;

  update devices
     set trial_used_at = coalesce(trial_used_at, now())
   where fingerprint = p_fingerprint;

  return jsonb_build_object(
    'ok', true,
    'subscription_id', v_sub_id,
    'period_end', v_end,
    'days', p_days
  );
end $$;

grant execute on function public.admin_refresh_trial(text, text, int)
  to anon, authenticated;

