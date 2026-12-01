-- SASTIFY Seller Workspace v2 (additive migration; preserves existing data)
alter table public.shop_sellers
 add column if not exists shop_username text,
 add column if not exists shop_slug text,
 add column if not exists shop_logo_url text,
 add column if not exists shop_cover_url text,
 add column if not exists shop_created_at timestamptz;

create unique index if not exists shop_sellers_username_unique
 on public.shop_sellers(lower(shop_username)) where shop_username is not null;
create unique index if not exists shop_sellers_slug_unique
 on public.shop_sellers(lower(shop_slug)) where shop_slug is not null;

alter table public.shop_products
 add column if not exists brand text,
 add column if not exists sku text,
 add column if not exists compare_at_price numeric(12,2),
 add column if not exists color_options text[] not null default '{}',
 add column if not exists size_options text[] not null default '{}',
 add column if not exists image_urls jsonb not null default '[]'::jsonb,
 add column if not exists attributes jsonb not null default '{}'::jsonb;

create table if not exists public.shop_messages(
 id uuid primary key default gen_random_uuid(),
 product_id uuid references public.shop_products(id) on delete set null,
 sender_id uuid not null references auth.users(id) on delete cascade,
 recipient_id uuid not null references auth.users(id) on delete cascade,
 message text not null check(length(trim(message)) between 1 and 4000),
 created_at timestamptz not null default now(),
 read_at timestamptz,
 constraint shop_messages_distinct_users check(sender_id<>recipient_id)
);
create index if not exists shop_messages_conversation_idx
 on public.shop_messages(least(sender_id,recipient_id),greatest(sender_id,recipient_id),created_at desc);
alter table public.shop_messages enable row level security;
grant select,insert,update on public.shop_messages to authenticated;
drop policy if exists shop_messages_participant_read on public.shop_messages;
create policy shop_messages_participant_read on public.shop_messages for select to authenticated
 using(sender_id=auth.uid() or recipient_id=auth.uid());
drop policy if exists shop_messages_sender_insert on public.shop_messages;
create policy shop_messages_sender_insert on public.shop_messages for insert to authenticated
 with check(sender_id=auth.uid() and recipient_id<>auth.uid() and length(trim(message)) between 1 and 4000
 and product_id is not null and exists(select 1 from public.shop_products p where p.id=shop_messages.product_id
   and p.status='approved' and (p.seller_id=recipient_id or p.seller_id=sender_id)));
drop policy if exists shop_messages_recipient_update on public.shop_messages;
create policy shop_messages_recipient_update on public.shop_messages for update to authenticated
 using(recipient_id=auth.uid()) with check(recipient_id=auth.uid());

create or replace function public.shop_require_active_plan()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
 if new.shop_slug is distinct from old.shop_slug and new.shop_slug is not null then
  if not exists(select 1 from public.shop_subscriptions sub where sub.seller_id=new.user_id
    and sub.status='active' and (sub.ends_at is null or sub.ends_at>now())) then
   raise exception 'An approved active Lifetime seller plan is required to create your shop';
  end if;
  new.shop_created_at=coalesce(new.shop_created_at,now());
 end if;
 return new;
end; $$;
drop trigger if exists shop_require_active_plan_trigger on public.shop_sellers;
create trigger shop_require_active_plan_trigger before update on public.shop_sellers
for each row execute function public.shop_require_active_plan();

-- Seller can read/update own shop profile; public shop identity remains available via the safe directory view.
create or replace view public.shop_public_sellers
with (security_barrier=true) as
select user_id,shop_name,description,status,shop_username,shop_slug,shop_logo_url,shop_cover_url
from public.shop_sellers where status='approved' and shop_slug is not null;
revoke all on public.shop_public_sellers from public;
grant select on public.shop_public_sellers to anon,authenticated;



-- Enforce the active plan's product allowance; -1 means unlimited.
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
 if v_limit<>-1 and v_count>=v_limit then raise exception 'Your seller plan product limit has been reached'; end if;
 return new;
end; $$;
drop trigger if exists shop_product_plan_limit on public.shop_products;
create trigger shop_product_plan_limit before insert on public.shop_products
for each row execute function public.shop_enforce_product_plan();

-- Secure one-step publish: seller can publish only their own product with an active Lifetime plan.
create or replace function public.shop_seller_publish_product(p_product jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_user uuid:=auth.uid(); v_product_id uuid;
begin
 if v_user is null then raise exception 'Login required' using errcode='42501'; end if;
 if not exists(select 1 from public.shop_sellers s where s.user_id=v_user and s.status='approved' and s.shop_slug is not null) then
  raise exception 'Create and activate your SASTIFY shop before publishing products';
 end if;
 if not exists(select 1 from public.shop_subscriptions sub where sub.seller_id=v_user and sub.status='active' and (sub.ends_at is null or sub.ends_at>now())) then
  raise exception 'An active Lifetime Seller plan is required';
 end if;
 insert into public.shop_products(
  seller_id,category_id,title,description,brand,sku,price_bdt,compare_at_price,
  stock_quantity,color_options,size_options,attributes,image_url,image_urls,status
 ) values(
  v_user,nullif(p_product->>'category_id','')::bigint,
  trim(p_product->>'title'),p_product->>'description',p_product->>'brand',p_product->>'sku',
  (p_product->>'price_bdt')::numeric,nullif(p_product->>'compare_at_price','')::numeric,
  (p_product->>'stock_quantity')::int,
  coalesce(array(select jsonb_array_elements_text(coalesce(p_product->'color_options','[]'::jsonb))),'{}'),
  coalesce(array(select jsonb_array_elements_text(coalesce(p_product->'size_options','[]'::jsonb))),'{}'),
  coalesce(p_product->'attributes','{}'::jsonb),p_product->>'image_url',
  coalesce(p_product->'image_urls','[]'::jsonb),'approved'
 ) returning id into v_product_id;
 return jsonb_build_object('success',true,'product_id',v_product_id,'status','approved');
end; $$;
revoke all on function public.shop_seller_publish_product(jsonb) from public,anon;
grant execute on function public.shop_seller_publish_product(jsonb) to authenticated;

notify pgrst,'reload schema';
select to_regclass('public.shop_messages') as messages_table,
       to_regclass('public.shop_products') as products_table;
