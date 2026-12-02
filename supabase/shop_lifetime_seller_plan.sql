-- SASTIFY Lifetime seller plan + private payment proof + owner settings permissions
-- Run once in Supabase SQL Editor. Existing shop applications/products are preserved.
alter table public.shop_plans drop constraint if exists shop_plans_duration_days_check;
alter table public.shop_plans add constraint shop_plans_duration_days_check check(duration_days>=0);
alter table public.shop_plans drop constraint if exists shop_plans_product_limit_check;
alter table public.shop_plans add constraint shop_plans_product_limit_check check(product_limit = -1 or product_limit > 0);
alter table public.shop_subscriptions add column if not exists payment_screenshot_path text;

-- PostgREST table privileges: RLS still restricts plan updates to the owner policy.
grant select on public.shop_plans to anon, authenticated;
grant update on public.shop_plans to authenticated;
drop policy if exists shop_plans_owner_manage on public.shop_plans;
create policy shop_plans_owner_manage on public.shop_plans for all to authenticated
using (public.is_sastify_owner()) with check (public.is_sastify_owner());

update public.shop_plans set is_active=false where name <> 'Lifetime';
insert into public.shop_plans(name,fee_bdt,duration_days,product_limit,is_active)
values('Lifetime',199,0,-1,true)
on conflict(name) do update set fee_bdt=excluded.fee_bdt,duration_days=0,product_limit=excluded.product_limit,is_active=true;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('seller-plan-payments','seller-plan-payments',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=false,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];

drop policy if exists seller_plan_proof_upload on storage.objects;
create policy seller_plan_proof_upload on storage.objects for insert to authenticated
with check(bucket_id='seller-plan-payments' and (storage.foldername(name))[1]=auth.uid()::text
and exists(select 1 from public.shop_sellers s where s.user_id=auth.uid() and s.status='approved'));
drop policy if exists seller_plan_proof_owner_read on storage.objects;
create policy seller_plan_proof_owner_read on storage.objects for select to authenticated
using(bucket_id='seller-plan-payments' and public.is_sastify_owner());

create or replace function public.shop_enforce_product_plan()
returns trigger language plpgsql set search_path = '' as $$
declare v_limit int; v_count int;
begin
 if public.is_sastify_owner() then return new; end if;
 select p.product_limit into v_limit
 from public.shop_subscriptions sub join public.shop_plans p on p.id=sub.plan_id and p.is_active
 where sub.seller_id=new.seller_id and sub.status='active'
 and (sub.ends_at is null or sub.ends_at>now())
 order by sub.created_at desc limit 1;
 if v_limit is null then raise exception 'An active Lifetime seller plan is required before adding products'; end if;
 select count(*) into v_count from public.shop_products where seller_id=new.seller_id and status<>'archived';
 if v_limit <> -1 and v_count>=v_limit then raise exception 'Your Lifetime seller plan product limit has been reached'; end if;
 return new;
end; $$;
drop trigger if exists shop_product_plan_limit on public.shop_products;
create trigger shop_product_plan_limit before insert on public.shop_products
for each row execute function public.shop_enforce_product_plan();

create or replace function public.shop_admin_review_subscription(p_subscription_id uuid,p_new_status text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_sub public.shop_subscriptions%rowtype; v_status text:=lower(trim(p_new_status));
begin
 if auth.uid() is null or not public.is_sastify_owner() then raise exception 'SASTIFY Owner access required' using errcode='42501'; end if;
 if v_status not in ('active','rejected') then raise exception 'Invalid subscription status'; end if;
 select * into v_sub from public.shop_subscriptions where id=p_subscription_id for update;
 if not found then raise exception 'Subscription not found'; end if;
 if v_status='active' then
  update public.shop_subscriptions set status='active',starts_at=now(),ends_at=null,reviewed_by=auth.uid() where id=p_subscription_id;
 else
  update public.shop_subscriptions set status='rejected',reviewed_by=auth.uid() where id=p_subscription_id;
 end if;
 return jsonb_build_object('success',true,'subscription_id',p_subscription_id,'status',v_status,'lifetime',v_status='active');
end; $$;
revoke all on function public.shop_admin_review_subscription(uuid,text) from public,anon;
grant execute on function public.shop_admin_review_subscription(uuid,text) to authenticated;
notify pgrst,'reload schema';
select id,name,fee_bdt,duration_days,product_limit,is_active from public.shop_plans where name='Lifetime';


-- Secure owner-only RPC for saving Lifetime Seller Plan settings.
-- This avoids direct PostgREST UPDATE policy/returning issues in the admin page.
create or replace function public.shop_admin_update_plan_settings(
 p_fee_bdt numeric,
 p_product_limit integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_plan public.shop_plans%rowtype;
begin
 if auth.uid() is null or not public.is_sastify_owner() then
  raise exception 'SASTIFY Owner access required' using errcode='42501';
 end if;
 if p_fee_bdt is null or p_fee_bdt < 0 then
  raise exception 'Enter a valid one-time price';
 end if;
 if p_product_limit is null or p_product_limit = 0 or p_product_limit < -1 then
  raise exception 'Product limit must be -1 or a positive whole number';
 end if;

 update public.shop_plans
 set fee_bdt=p_fee_bdt, product_limit=p_product_limit, duration_days=0
 where name='Lifetime' and is_active=true
 returning * into v_plan;

 if not found then
  raise exception 'Active Lifetime plan was not found';
 end if;

 return jsonb_build_object(
  'success',true,
  'id',v_plan.id,
  'name',v_plan.name,
  'fee_bdt',v_plan.fee_bdt,
  'product_limit',v_plan.product_limit
 );
end;
$$;
revoke all on function public.shop_admin_update_plan_settings(numeric,integer) from public,anon;
grant execute on function public.shop_admin_update_plan_settings(numeric,integer) to authenticated;
notify pgrst,'reload schema';
