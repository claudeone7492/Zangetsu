-- Subscription writes are server-only.
--
-- These functions move a subscription into an entitled state (or revoke one)
-- without checking a payment, promo redemption, seat, or referral credit. They
-- are called only by the edge functions, which use the service-role key. The
-- public client must never be able to invoke them directly: otherwise any
-- device that knows a session/subscription id could mint itself a free period
-- or cancel another device.
--
-- They happened to fail for anon because the invoker role has no table grants.
-- That is an accident of the current grants, not a security boundary, so make
-- the boundary explicit.

revoke execute on function public.start_subscription_period(uuid, text, text)
  from public, anon, authenticated;
revoke execute on function public.renew_subscription(uuid, text)
  from public, anon, authenticated;
revoke execute on function public.revoke_subscription(uuid)
  from public, anon, authenticated;
revoke execute on function public.refresh_subscription_state(uuid)
  from public, anon, authenticated;

-- Promo redemption is recorded by the edge functions after a successful
-- charge/free activation. A client calling it directly can only burn a code,
-- but it is still a server-side write and has no client caller.
revoke execute on function public.redeem_promo(text, text, text, integer, integer, text)
  from anon, authenticated;

-- Fingerprint-to-session lookup is used by the subscription edge function.
revoke execute on function public.get_subscription_session(text, text)
  from anon, authenticated;

grant execute on function public.start_subscription_period(uuid, text, text)
  to service_role;
grant execute on function public.renew_subscription(uuid, text)
  to service_role;
grant execute on function public.revoke_subscription(uuid)
  to service_role;
grant execute on function public.refresh_subscription_state(uuid)
  to service_role;
grant execute on function public.redeem_promo(text, text, text, integer, integer, text)
  to service_role;
grant execute on function public.get_subscription_session(text, text)
  to service_role;
