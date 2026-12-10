-- Clicks are written for whoever shares a link, so the useful question is
-- per code: how many visits did it get, when was the last one, and does it
-- still belong to someone. This view answers that in one row per code.
create or replace view public.referral_click_stats
with (security_invoker = true) as
select
  c.code,
  c.owner_fingerprint is not null as is_owned,
  count(k.id) as clicks,
  count(k.id) filter (where k.created_at > now() - interval '7 days') as clicks_7d,
  min(k.created_at) as first_click_at,
  max(k.created_at) as last_click_at
from public.referral_codes c
left join public.referral_clicks k on k.code = c.code
group by c.code, c.owner_fingerprint;

revoke all on public.referral_click_stats from anon, authenticated;
