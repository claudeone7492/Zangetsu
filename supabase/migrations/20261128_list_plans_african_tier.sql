-- Make the final `list_plans` agree with the charge routing on every database.
--
-- `20261127_region_pricing.sql` sorts after both `20261127_african_tier.sql`
-- and `20261127_paywall_country_from_request.sql`, so a fresh `supabase db
-- push` applies it last and restores the old behaviour: the $1 tier only for
-- Korapay's 18 countries, and the client's locale instead of the request
-- country. Production databases that applied the commits in order already have
-- the correct function, which is why this drifted unnoticed.
--
-- Re-state the finished function here, after every earlier migration, so a
-- fresh project and an existing one converge on the same answer:
--   * whole continent at the $1 tier (`price_usd_cents`);
--   * the rest of the world at the overseas tier (`price_intl_usd_cents`);
--   * country from the trusted request header first, then the client hint —
--     the same order `resolvePaymentCountry` uses for the charge.
--
-- The country list mirrors AFRICAN_COUNTRIES in
-- supabase/functions/_shared/charge_currency.ts.

create or replace function public.request_country()
returns text
language sql
stable
as $$
  select c
  from (
    select upper(btrim(coalesce(
             current_setting('request.headers', true)::jsonb ->> 'cf-ipcountry',
             current_setting('request.headers', true)::jsonb ->> 'x-country-code',
             current_setting('request.headers', true)::jsonb ->> 'x-vercel-ip-country',
             current_setting('request.headers', true)::jsonb ->> 'x-geo-country',
             current_setting('request.headers', true)::jsonb ->> 'x-appengine-country',
             current_setting('request.headers', true)::jsonb ->> 'x-client-country'
           ))) as c
  ) s
  where c ~ '^[A-Z]{2}$' and c not in ('XX', 'T1');
$$;

grant execute on function public.request_country() to anon, authenticated;

create or replace function public.is_african_country(p_country text)
returns boolean
language sql
immutable
as $$
  select upper(coalesce(p_country, '')) = any (array[
    'DZ', 'AO', 'BJ', 'BW', 'BF', 'BI', 'CV', 'CM', 'CF',
    'TD', 'KM', 'CG', 'CD', 'CI', 'DJ', 'EG', 'GQ', 'ER',
    'SZ', 'ET', 'GA', 'GM', 'GH', 'GN', 'GW', 'KE', 'LS',
    'LR', 'LY', 'MG', 'MW', 'ML', 'MR', 'MU', 'MA', 'MZ',
    'NA', 'NE', 'NG', 'RW', 'ST', 'SN', 'SC', 'SL', 'SO',
    'ZA', 'SS', 'SD', 'TZ', 'TG', 'TN', 'UG', 'ZM', 'ZW'
  ]);
$$;

grant execute on function public.is_african_country(text) to anon, authenticated;

drop function if exists public.list_plans(text);

create function public.list_plans(p_country text default null)
returns table(
  key text,
  label text,
  price_usd_cents integer,
  price_intl_usd_cents integer,
  period_days integer,
  trial_days integer,
  features jsonb,
  sort_order integer
)
language sql
security definer
set search_path to 'public'
as $$
  select p.key,
         p.label,
         case
           when public.is_african_country(
             coalesce(public.request_country(), p_country)
           ) then p.price_usd_cents
           else p.price_intl_usd_cents
         end as price_usd_cents,
         p.price_intl_usd_cents,
         p.period_days,
         p.trial_days,
         p.features,
         p.sort_order
  from subscription_plans p
  where p.active and p.key like 'stream_%'
  order by p.sort_order;
$$;

grant execute on function public.list_plans(text) to anon, authenticated;
