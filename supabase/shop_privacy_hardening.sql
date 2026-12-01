-- SASTIFY Shop privacy hardening
-- Run after supabase/shop_foundation.sql
-- Hide seller phone and mobile-wallet numbers from the public directory.

drop policy if exists shop_sellers_read on public.shop_sellers;
create policy shop_sellers_read on public.shop_sellers
for select to authenticated
using (user_id = auth.uid() or public.is_sastify_owner());

create or replace view public.shop_public_sellers
with (security_barrier = true)
as
select user_id, shop_name, description, status
from public.shop_sellers
where status = 'approved';

revoke all on public.shop_public_sellers from public;
grant select on public.shop_public_sellers to anon, authenticated;
revoke select on public.shop_sellers from anon;

notify pgrst, 'reload schema';
select to_regclass('public.shop_public_sellers') as public_seller_directory;
