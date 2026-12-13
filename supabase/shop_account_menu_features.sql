-- SASTIFY account menu: saved delivery addresses and verified-purchase reviews
create table if not exists public.shop_saved_addresses (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 recipient_name text not null,
 phone text not null,
 address_line text not null,
 area text,
 city text not null,
 postal_code text,
 delivery_note text,
 is_default boolean not null default false,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists shop_saved_addresses_user_idx on public.shop_saved_addresses(user_id);
alter table public.shop_saved_addresses enable row level security;
drop policy if exists "Users manage own saved addresses" on public.shop_saved_addresses;
create policy "Users manage own saved addresses" on public.shop_saved_addresses for all to authenticated
 using (user_id = auth.uid()) with check (user_id = auth.uid());

create table if not exists public.shop_product_reviews (
 id uuid primary key default gen_random_uuid(),
 order_item_id uuid not null unique references public.shop_order_items(id) on delete cascade,
 order_id uuid not null references public.shop_orders(id) on delete cascade,
 product_id uuid references public.shop_products(id) on delete set null,
 buyer_id uuid not null references auth.users(id) on delete cascade,
 seller_id uuid references auth.users(id) on delete set null,
 rating smallint not null check (rating between 1 and 5),
 review_text text not null default '',
 status text not null default 'published' check (status in ('pending','published','hidden')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists shop_product_reviews_buyer_idx on public.shop_product_reviews(buyer_id,created_at desc);
create index if not exists shop_product_reviews_product_idx on public.shop_product_reviews(product_id,status,created_at desc);
alter table public.shop_product_reviews enable row level security;
drop policy if exists "Buyers read own reviews" on public.shop_product_reviews;
create policy "Buyers read own reviews" on public.shop_product_reviews for select to authenticated using (buyer_id=auth.uid());
drop policy if exists "Public read published reviews" on public.shop_product_reviews;
create policy "Public read published reviews" on public.shop_product_reviews for select to anon,authenticated using (status='published');

create or replace function public.shop_submit_product_review(p_order_item_id uuid,p_rating integer,p_review_text text default '')
returns uuid language plpgsql security definer set search_path=public,auth
as $$
declare v_buyer uuid:=auth.uid(); v_order_id uuid; v_product_id uuid; v_seller_id uuid; v_status text; v_review_id uuid;
begin
 if v_buyer is null then raise exception 'Please log in to submit a review.'; end if;
 if p_rating is null or p_rating<1 or p_rating>5 then raise exception 'Choose a rating from 1 to 5 stars.'; end if;
 select oi.order_id,oi.product_id,o.seller_id,o.order_status
 into v_order_id,v_product_id,v_seller_id,v_status
 from public.shop_order_items oi join public.shop_orders o on o.id=oi.order_id
 where oi.id=p_order_item_id and o.buyer_id=v_buyer;
 if v_order_id is null then raise exception 'This purchased item could not be found in your account.'; end if;
 if lower(coalesce(v_status,''))<>'delivered' then raise exception 'You can review a product after its order is delivered.'; end if;
 insert into public.shop_product_reviews(order_item_id,order_id,product_id,buyer_id,seller_id,rating,review_text,status)
 values(p_order_item_id,v_order_id,v_product_id,v_buyer,v_seller_id,p_rating,left(coalesce(p_review_text,''),1500),'published')
 on conflict(order_item_id) do update set rating=excluded.rating,review_text=excluded.review_text,updated_at=now(),status='published'
 returning id into v_review_id;
 return v_review_id;
end; $$;
revoke all on function public.shop_submit_product_review(uuid,integer,text) from public;
grant execute on function public.shop_submit_product_review(uuid,integer,text) to authenticated;
grant select,insert,update,delete on public.shop_saved_addresses to authenticated;
grant select on public.shop_product_reviews to anon,authenticated;
