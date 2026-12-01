-- SASTIFY Shop transactional checkout and approval protection
-- Run after shop_foundation.sql and shop_manual_payments.sql.
-- This migration is additive; it does not modify or remove profiles/auth tables.

-- Sellers must not approve their own shop applications.
create or replace function public.shop_guard_seller_status()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.status is distinct from old.status and not public.is_sastify_owner() then
    raise exception 'Only SASTIFY Admin can change seller approval status' using errcode='42501';
  end if;
  return new;
end;
$$;
drop trigger if exists shop_seller_status_guard on public.shop_sellers;
create trigger shop_seller_status_guard
before update on public.shop_sellers
for each row execute function public.shop_guard_seller_status();

-- Sellers must not approve their own products.
create or replace function public.shop_guard_product_status()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.status is distinct from old.status and not public.is_sastify_owner() then
    raise exception 'Only SASTIFY Admin can change product approval status' using errcode='42501';
  end if;
  return new;
end;
$$;
drop trigger if exists shop_product_status_guard on public.shop_products;
create trigger shop_product_status_guard
before update on public.shop_products
for each row execute function public.shop_guard_product_status();

-- The server calculates prices, groups items by seller, locks stock rows,
-- creates orders and snapshots order items in one transaction.
create or replace function public.shop_place_order(
  p_items jsonb,
  p_shipping_name text,
  p_shipping_phone text,
  p_shipping_address text,
  p_payment_method text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_buyer uuid := auth.uid();
  v_method text := lower(trim(coalesce(p_payment_method,'')));
  v_item jsonb;
  v_product public.shop_products%rowtype;
  v_seller uuid;
  v_order_id uuid;
  v_order_number bigint;
  v_qty int;
  v_total numeric(12,2);
  v_group jsonb;
  v_result jsonb := '[]'::jsonb;
  v_seen uuid[] := array[]::uuid[];
begin
  if v_buyer is null then raise exception 'Login required' using errcode='42501'; end if;
  if length(trim(coalesce(p_shipping_name,''))) < 2 then raise exception 'Enter your full name'; end if;
  if length(trim(coalesce(p_shipping_phone,''))) < 8 then raise exception 'Enter a valid phone number'; end if;
  if length(trim(coalesce(p_shipping_address,''))) < 8 then raise exception 'Enter your delivery address'; end if;
  if v_method not in ('cod','bkash','nagad','rocket') then raise exception 'Invalid payment method'; end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items)=0 then raise exception 'Your cart is empty'; end if;

  -- Lock and validate every distinct product before creating any order.
  for v_item in select value from jsonb_array_elements(p_items)
  loop
    if not (v_item ? 'product_id') or not (v_item ? 'quantity') then
      raise exception 'Invalid cart item';
    end if;
    if (v_item->>'product_id') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'Invalid product';
    end if;
    v_qty := (v_item->>'quantity')::int;
    if v_qty < 1 or v_qty > 50 then raise exception 'Quantity must be between 1 and 50'; end if;
    if (v_item->>'product_id')::uuid = any(v_seen) then
      raise exception 'Duplicate product in cart';
    end if;
    v_seen := array_append(v_seen,(v_item->>'product_id')::uuid);
    select * into v_product from public.shop_products
      where id=(v_item->>'product_id')::uuid and status='approved'
      for update;
    if not found then raise exception 'A product is no longer available'; end if;
    if v_product.stock_quantity < v_qty then
      raise exception 'Not enough stock for product: %',v_product.title;
    end if;
    if not exists(select 1 from public.shop_sellers s where s.user_id=v_product.seller_id and s.status='approved') then
      raise exception 'A seller is not currently approved';
    end if;
  end loop;

  -- One order per seller, with the amount computed only from database prices.
  for v_group in
    select jsonb_build_object('seller_id',p.seller_id,'items',jsonb_agg(jsonb_build_object(
      'product_id',p.id,'title',p.title,'price',p.price_bdt,'quantity',(i.value->>'quantity')::int
    ))) as data
    from jsonb_array_elements(p_items) i(value)
    join public.shop_products p on p.id=(i.value->>'product_id')::uuid
    group by p.seller_id
  loop
    v_seller := (v_group.data->>'seller_id')::uuid;
    v_total := 0;
    for v_item in select value from jsonb_array_elements(v_group.data->'items')
    loop
      v_total := v_total + (v_item->>'price')::numeric * (v_item->>'quantity')::int;
    end loop;

    insert into public.shop_orders(
      buyer_id,seller_id,payment_method,payment_status,order_status,total_bdt,
      shipping_name,shipping_phone,shipping_address
    ) values(
      v_buyer,v_seller,v_method,'pending','pending',v_total,
      trim(p_shipping_name),trim(p_shipping_phone),trim(p_shipping_address)
    ) returning id,order_number into v_order_id,v_order_number;

    for v_item in select value from jsonb_array_elements(v_group.data->'items')
    loop
      insert into public.shop_order_items(
        order_id,product_id,product_title,unit_price_bdt,quantity,line_total_bdt
      ) values(
        v_order_id,(v_item->>'product_id')::uuid,v_item->>'title',
        (v_item->>'price')::numeric,(v_item->>'quantity')::int,
        (v_item->>'price')::numeric*(v_item->>'quantity')::int
      );
      update public.shop_products
        set stock_quantity=stock_quantity-(v_item->>'quantity')::int,updated_at=now()
        where id=(v_item->>'product_id')::uuid;
    end loop;
    v_result := v_result || jsonb_build_array(jsonb_build_object(
      'order_id',v_order_id,'order_number',v_order_number,'seller_id',v_seller,
      'total_bdt',v_total,'payment_method',v_method,'order_status','pending'
    ));
  end loop;
  return jsonb_build_object('success',true,'orders',v_result);
end;
$$;
revoke all on function public.shop_place_order(jsonb,text,text,text,text) from public,anon;
grant execute on function public.shop_place_order(jsonb,text,text,text,text) to authenticated;

-- Direct table inserts would bypass server-side price/stock validation.
revoke insert on public.shop_orders from authenticated;
revoke insert on public.shop_order_items from authenticated;

-- Allow Owner-only category management through the existing RLS owner policy.
grant insert,update,delete on public.shop_categories to authenticated;


-- Enforce an active paid seller plan before a seller can submit products.
create or replace function public.shop_enforce_product_plan()
returns trigger language plpgsql set search_path = '' as $$
declare
  v_limit int;
  v_count int;
begin
  if public.is_sastify_owner() then return new; end if;
  select p.product_limit into v_limit
  from public.shop_subscriptions sub
  join public.shop_plans p on p.id=sub.plan_id and p.is_active
  where sub.seller_id=new.seller_id
    and sub.status='active'
    and sub.ends_at > now()
  order by sub.ends_at desc
  limit 1;
  if v_limit is null then
    raise exception 'An active paid seller plan is required before adding products';
  end if;
  select count(*) into v_count from public.shop_products
  where seller_id=new.seller_id and status <> 'archived';
  if v_count >= v_limit then
    raise exception 'Your seller plan product limit has been reached';
  end if;
  return new;
end;
$$;
drop trigger if exists shop_product_plan_limit on public.shop_products;
create trigger shop_product_plan_limit
before insert on public.shop_products
for each row execute function public.shop_enforce_product_plan();


-- Owner reviews seller-plan payments and starts the plan clock only on approval.
create or replace function public.shop_admin_review_subscription(
  p_subscription_id uuid,
  p_new_status text
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_sub public.shop_subscriptions%rowtype;
  v_days int;
  v_status text := lower(trim(p_new_status));
begin
  if auth.uid() is null or not public.is_sastify_owner() then
    raise exception 'SASTIFY Owner access required' using errcode='42501';
  end if;
  if v_status not in ('active','rejected') then raise exception 'Invalid subscription status'; end if;
  select * into v_sub from public.shop_subscriptions where id=p_subscription_id for update;
  if not found then raise exception 'Subscription not found'; end if;
  if v_status='active' then
    select duration_days into v_days from public.shop_plans where id=v_sub.plan_id and is_active;
    if v_days is null then raise exception 'Seller plan is unavailable'; end if;
    update public.shop_subscriptions set status='active',starts_at=now(),
      ends_at=now()+make_interval(days=>v_days),reviewed_by=auth.uid()
      where id=p_subscription_id;
  else
    update public.shop_subscriptions set status='rejected',reviewed_by=auth.uid()
      where id=p_subscription_id;
  end if;
  return jsonb_build_object('success',true,'subscription_id',p_subscription_id,'status',v_status);
end;
$$;
revoke all on function public.shop_admin_review_subscription(uuid,text) from public,anon;
grant execute on function public.shop_admin_review_subscription(uuid,text) to authenticated;

notify pgrst,'reload schema';
select
 to_regprocedure('public.shop_place_order(jsonb,text,text,text,text)') as secure_checkout_rpc,
 (select count(*) from pg_trigger where tgname='shop_seller_status_guard' and not tgisinternal) as seller_status_guard,
 (select count(*) from pg_trigger where tgname='shop_product_status_guard' and not tgisinternal) as product_status_guard;
