-- =============================================================================
-- Zangetsu referral programme
--
-- Every device gets a share code. A new device can redeem one before it
-- subscribes; when that referred device's first paid (or free) period
-- activates, the referrer earns 25% of one month. Four subscribed referrals
-- therefore cover one month, eight cover two. The credit can either be used
-- automatically at checkout or withdrawn to a bank account; withdrawing the
-- cash clears every available credit, so the following month is full price.
--
-- The tables are service-role only. The app talks to the SECURITY DEFINER
-- functions below, which validate the caller's own fingerprint and never
-- expose another device's raw fingerprint.
-- =============================================================================

create table if not exists public.referral_codes (
  owner_fingerprint text primary key
    references public.devices(fingerprint) on delete cascade,
  code              text not null unique,
  created_at        timestamptz not null default now()
);

create table if not exists public.referrals (
  id                  uuid primary key default gen_random_uuid(),
  referrer_fingerprint text not null
    references public.devices(fingerprint) on delete cascade,
  referred_fingerprint text not null unique
    references public.devices(fingerprint) on delete cascade,
  code                text not null,
  status              text not null default 'pending'
    check (status in ('pending', 'subscribed', 'cancelled')),
  plan_key            text,
  subscribed_at       timestamptz,
  created_at          timestamptz not null default now(),
  constraint referrals_not_self check (referrer_fingerprint <> referred_fingerprint)
);

create index if not exists referrals_referrer_idx
  on public.referrals (referrer_fingerprint, created_at desc);

create table if not exists public.referral_rewards (
  id                  uuid primary key default gen_random_uuid(),
  referrer_fingerprint text not null
    references public.devices(fingerprint) on delete cascade,
  referral_id         uuid not null unique
    references public.referrals(id) on delete cascade,
  percent             int not null default 25 check (percent between 1 and 100),
  amount_cents        int not null default 0 check (amount_cents >= 0),
  status              text not null default 'available'
    check (status in ('available', 'used', 'withdrawal_pending', 'withdrawn')),
  used_at             timestamptz,
  created_at          timestamptz not null default now()
);

create index if not exists referral_rewards_owner_idx
  on public.referral_rewards (referrer_fingerprint, status, created_at);

create table if not exists public.referral_withdrawals (
  id                  uuid primary key default gen_random_uuid(),
  fingerprint         text not null
    references public.devices(fingerprint) on delete cascade,
  amount_cents        int not null check (amount_cents > 0),
  bank_code           text not null,
  bank_name           text not null,
  account_number      text not null,
  account_name        text not null,
  status              text not null default 'pending'
    check (status in ('pending', 'paid', 'rejected')),
  created_at          timestamptz not null default now(),
  paid_at             timestamptz
);

create index if not exists referral_withdrawals_owner_idx
  on public.referral_withdrawals (fingerprint, created_at desc);

alter table public.referral_codes        enable row level security;
alter table public.referrals             enable row level security;
alter table public.referral_rewards      enable row level security;
alter table public.referral_withdrawals  enable row level security;

do $$ begin
  create policy admin_all_referral_codes on public.referral_codes
    for all to service_role using (true) with check (true);
exception when duplicate_object then null; end $$;
do $$ begin
  create policy admin_all_referrals on public.referrals
    for all to service_role using (true) with check (true);
exception when duplicate_object then null; end $$;
do $$ begin
  create policy admin_all_referral_rewards on public.referral_rewards
    for all to service_role using (true) with check (true);
exception when duplicate_object then null; end $$;
do $$ begin
  create policy admin_all_referral_withdrawals on public.referral_withdrawals
    for all to service_role using (true) with check (true);
exception when duplicate_object then null; end $$;

-- ---------------------------------------------------------------------------
-- 1. Stable, human-readable code per device.
-- ---------------------------------------------------------------------------
create or replace function public.ensure_referral_code(p_fingerprint text)
returns text
language plpgsql security definer set search_path = public as $$
declare
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_code text;
  v_existing text;
  i int;
begin
  if p_fingerprint is null or length(p_fingerprint) < 8 then
    raise exception 'invalid fingerprint';
  end if;

  select code into v_existing from referral_codes
  where owner_fingerprint = p_fingerprint;
  if v_existing is not null then return v_existing; end if;

  for i in 1..20 loop
    select 'ZANG' || string_agg(
             substr(v_alphabet,
                    1 + floor(random() * length(v_alphabet))::int, 1), '')
      into v_code
      from generate_series(1, 6);
    exit when not exists (select 1 from referral_codes where code = v_code);
  end loop;

  if v_code is null or exists (select 1 from referral_codes where code = v_code) then
    raise exception 'could not allocate a referral code';
  end if;

  insert into referral_codes (owner_fingerprint, code)
  values (p_fingerprint, v_code)
  on conflict (owner_fingerprint) do update set code = referral_codes.code
  returning code into v_code;
  return v_code;
end $$;

-- ---------------------------------------------------------------------------
-- 2. Redeem a code. The referred device must not already be subscribed and
--    cannot refer itself or be referred twice.
-- ---------------------------------------------------------------------------
create or replace function public.apply_referral_code(
  p_fingerprint text,
  p_code        text
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  v_owner text;
  v_ent record;
begin
  if p_fingerprint is null or length(p_fingerprint) < 8 then
    return jsonb_build_object('ok', false, 'error', 'invalid_fingerprint');
  end if;
  if v_code = '' then
    return jsonb_build_object('ok', false, 'error', 'bad_code');
  end if;

  select owner_fingerprint into v_owner from referral_codes where code = v_code;
  if v_owner is null then
    return jsonb_build_object('ok', false, 'error', 'bad_code');
  end if;
  if v_owner = p_fingerprint then
    return jsonb_build_object('ok', false, 'error', 'own_code');
  end if;
  if exists (select 1 from referrals where referred_fingerprint = p_fingerprint) then
    return jsonb_build_object('ok', false, 'error', 'already_referred');
  end if;

  select * into v_ent from device_entitlement(p_fingerprint);
  if coalesce(v_ent.entitled, false) then
    return jsonb_build_object('ok', false, 'error', 'already_subscribed');
  end if;

  insert into referrals (referrer_fingerprint, referred_fingerprint, code)
  values (v_owner, p_fingerprint, v_code);

  return jsonb_build_object('ok', true, 'percent', 25, 'code', v_code);
end $$;

-- ---------------------------------------------------------------------------
-- 3. The referrer's available credit. Capped at one free month at a time;
--    unused rewards stay available for the next month.
-- ---------------------------------------------------------------------------
create or replace function public.referral_discount(p_fingerprint text)
returns int
language sql security definer set search_path = public as $$
  select least(100, coalesce(sum(percent), 0)::int)
  from referral_rewards
  where referrer_fingerprint = p_fingerprint and status = 'available';
$$;

create or replace function public.consume_referral_credit(
  p_fingerprint text,
  p_percent     int
) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_left int := greatest(0, least(100, coalesce(p_percent, 0)));
  v_row referral_rewards%rowtype;
begin
  if v_left = 0 then return 0; end if;
  for v_row in
    select * from referral_rewards
    where referrer_fingerprint = p_fingerprint and status = 'available'
    order by created_at
    for update
  loop
    exit when v_left <= 0;
    -- Rewards are 25% each and credit is consumed in 25% steps, so a reward
    -- is either used whole or left for the next month.
    if v_row.percent <= v_left then
      update referral_rewards
         set status = 'used', used_at = now()
       where id = v_row.id;
      v_left := v_left - v_row.percent;
    end if;
  end loop;
  return greatest(0, least(100, coalesce(p_percent, 0))) - v_left;
end $$;

-- ---------------------------------------------------------------------------
-- 4. Summary for the referral screen.
-- ---------------------------------------------------------------------------
create or replace function public.referral_summary(p_fingerprint text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_code text;
  v_total int;
  v_subscribed int;
  v_pending int;
  v_percent int;
  v_cents int;
  v_rows jsonb;
begin
  v_code := ensure_referral_code(p_fingerprint);

  select count(*), count(*) filter (where status = 'subscribed'),
         count(*) filter (where status = 'pending')
    into v_total, v_subscribed, v_pending
  from referrals where referrer_fingerprint = p_fingerprint;

  select least(100, coalesce(sum(percent), 0)::int),
         coalesce(sum(amount_cents), 0)::int
    into v_percent, v_cents
  from referral_rewards
  where referrer_fingerprint = p_fingerprint and status = 'available';

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', r.id,
           'label', 'Device ••••' || right(r.referred_fingerprint, 4),
           'status', r.status,
           'percent', coalesce(w.percent, 25),
           'amount_cents', coalesce(w.amount_cents, 0),
           'subscribed_at', r.subscribed_at,
           'created_at', r.created_at
         ) order by r.created_at desc), '[]'::jsonb)
    into v_rows
  from referrals r
  left join referral_rewards w on w.referral_id = r.id
  where r.referrer_fingerprint = p_fingerprint;

  return jsonb_build_object(
    'code', v_code,
    'total', v_total,
    'subscribed', v_subscribed,
    'pending', v_pending,
    'available_percent', v_percent,
    'available_cents', v_cents,
    'months_available', v_percent / 100,
    'referrals', v_rows
  );
end $$;

-- ---------------------------------------------------------------------------
-- 5. Withdraw the cash value. Withdrawing clears every available reward, so
--    the next subscription is charged at full price.
-- ---------------------------------------------------------------------------
create or replace function public.request_referral_withdrawal(
  p_fingerprint   text,
  p_bank_code     text,
  p_bank_name     text,
  p_account_number text,
  p_account_name  text
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_cents int;
  v_id uuid;
begin
  if p_fingerprint is null or length(p_fingerprint) < 8 then
    return jsonb_build_object('ok', false, 'error', 'invalid_fingerprint');
  end if;
  if coalesce(btrim(p_bank_code), '') = '' or
     coalesce(btrim(p_bank_name), '') = '' or
     coalesce(btrim(p_account_number), '') = '' or
     coalesce(btrim(p_account_name), '') = '' then
    return jsonb_build_object('ok', false, 'error', 'missing_bank_details');
  end if;

  select coalesce(sum(amount_cents), 0)::int into v_cents
  from referral_rewards
  where referrer_fingerprint = p_fingerprint and status = 'available';

  if v_cents <= 0 then
    return jsonb_build_object('ok', false, 'error', 'no_balance');
  end if;

  update referral_rewards
     set status = 'withdrawal_pending', used_at = now()
   where referrer_fingerprint = p_fingerprint and status = 'available';

  insert into referral_withdrawals
    (fingerprint, amount_cents, bank_code, bank_name,
     account_number, account_name)
  values
    (p_fingerprint, v_cents, btrim(p_bank_code), btrim(p_bank_name),
     btrim(p_account_number), btrim(p_account_name))
  returning id into v_id;

  return jsonb_build_object(
    'ok', true, 'id', v_id, 'amount_cents', v_cents,
    'status', 'pending');
end $$;

create or replace function public.referral_withdrawals(p_fingerprint text)
returns table (
  id uuid,
  amount_cents int,
  bank_name text,
  account_number text,
  account_name text,
  status text,
  created_at timestamptz,
  paid_at timestamptz
)
language sql security definer set search_path = public as $$
  select id, amount_cents, bank_name, account_number, account_name,
         status, created_at, paid_at
  from referral_withdrawals
  where fingerprint = p_fingerprint
  order by created_at desc;
$$;

-- ---------------------------------------------------------------------------
-- 6. A referred device activating a subscription earns the referrer 25%.
--    This runs for trial, paid and free-promo activations alike.
-- ---------------------------------------------------------------------------
alter table public.subscriptions
  add column if not exists referral_percent_used int not null default 0,
  add column if not exists referral_consumed_at timestamptz;

create or replace function public.referral_activation()
returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_fp text;
  v_ref referrals%rowtype;
  v_price int;
begin
  select fingerprint into v_fp
  from devices where session_id = new.subscriber_session_id
  limit 1;
  if v_fp is null then return new; end if;

  if new.status in ('active', 'trial', 'grace') then
    -- Award once, on the transition into an entitled state.
    if tg_op = 'INSERT' or old.status is distinct from new.status then
      for v_ref in
        select * from referrals
        where referred_fingerprint = v_fp and status = 'pending'
        for update
      loop
        update referrals
           set status = 'subscribed', subscribed_at = now(),
               plan_key = new.plan_key
         where id = v_ref.id;

        select coalesce(price_usd_cents, 0) into v_price
        from subscription_plans where key = new.plan_key;

        insert into referral_rewards
          (referrer_fingerprint, referral_id, percent, amount_cents)
        values
          (v_ref.referrer_fingerprint, v_ref.id, 25,
           round(v_price * 0.25)::int)
        on conflict (referral_id) do nothing;
      end loop;
    end if;

    -- Consume the credit this checkout actually used. Marking the row keeps
    -- the trigger from consuming twice if the subscription is updated again.
    if coalesce(new.referral_percent_used, 0) > 0
       and new.referral_consumed_at is null then
      perform consume_referral_credit(v_fp, new.referral_percent_used);
      update subscriptions
         set referral_consumed_at = now()
       where id = new.id;
    end if;
  end if;
  return new;
end $$;

drop trigger if exists referral_activation on public.subscriptions;
create trigger referral_activation
after insert or update
on public.subscriptions
for each row execute function public.referral_activation();

-- ---------------------------------------------------------------------------
-- 7. API surface.
-- ---------------------------------------------------------------------------
revoke all on function public.ensure_referral_code(text) from public, anon, authenticated;
revoke all on function public.apply_referral_code(text, text) from public, anon, authenticated;
revoke all on function public.referral_discount(text) from public, anon, authenticated;
revoke all on function public.consume_referral_credit(text, int) from public, anon, authenticated;
revoke all on function public.referral_summary(text) from public, anon, authenticated;
revoke all on function public.request_referral_withdrawal(text, text, text, text, text) from public, anon, authenticated;
revoke all on function public.referral_withdrawals(text) from public, anon, authenticated;

grant execute on function public.ensure_referral_code(text) to anon, authenticated;
grant execute on function public.apply_referral_code(text, text) to anon, authenticated;
grant execute on function public.referral_discount(text) to anon, authenticated;
grant execute on function public.referral_summary(text) to anon, authenticated;
grant execute on function public.request_referral_withdrawal(text, text, text, text, text) to anon, authenticated;
grant execute on function public.referral_withdrawals(text) to anon, authenticated;

notify pgrst, 'reload schema';

