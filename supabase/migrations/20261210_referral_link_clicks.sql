-- Counts visits to the referral invite page, so a shared link's click → referral
-- funnel is visible. The page is static (it has no server of its own), so this
-- RPC is the only place a click can be recorded.
--
-- A row is written only for a code that exists, so a mistyped or invented code
-- cannot inflate the table. Clicks are never joined back to a device: the row
-- carries no fingerprint and no IP, which keeps the counter out of the
-- entitlement path and out of anything that would need consent to store.

create table if not exists public.referral_clicks (
  id         uuid primary key default gen_random_uuid(),
  code       text not null,
  created_at timestamptz not null default now()
);

create index if not exists referral_clicks_code_idx
  on public.referral_clicks (code, created_at desc);

alter table public.referral_clicks enable row level security;

do $$ begin
  create policy admin_all_referral_clicks on public.referral_clicks
    for all to service_role using (true) with check (true);
exception when duplicate_object then null; end $$;

-- Supabase grants new tables in `public` to anon/authenticated by default. The
-- only writer is the definer function below, so neither role needs the table
-- itself; RLS would refuse them anyway, but the grant should not exist to be
-- relied on.
revoke all on public.referral_clicks from anon, authenticated;

create or replace function public.record_referral_click(p_code text)
returns void
language plpgsql security definer set search_path = public as $$
declare
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  if v_code = '' then return; end if;
  if not exists (select 1 from referral_codes where code = v_code) then return; end if;
  insert into referral_clicks (code) values (v_code);
end $$;

revoke all on function public.record_referral_click(text) from public, anon, authenticated;
grant execute on function public.record_referral_click(text) to anon, authenticated;

notify pgrst, 'reload schema';
