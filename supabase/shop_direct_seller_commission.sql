-- SASTIFY Direct Seller Payment + Marketplace Commission (v1)
-- Run once in Supabase SQL Editor after shop_foundation.sql and shop_checkout_hardening.sql.
-- Buyer pays the seller directly. SASTIFY records commission only after a paid/COD order is delivered.
create extension if not exists pgcrypto;
create table if not exists public.shop_commission_settings (
 id boolean primary key default true check(id=true),
 commission_percent numeric(5,2) not null default 5.00 check(commission_percent between 0 and 30),
 bkash_number text not null default '', nagad_number text not null default '', rocket_number text not null default '',
 updated_at timestamptz not null default now(), updated_by uuid references auth.users(id)
);
insert into public.shop_commission_settings(id) values(true) on conflict(id) do nothing;
alter table public.shop_commission_settings enable row level security;
revoke all on public.shop_commission_settings from anon,authenticated;
grant select on public.shop_commission_settings to authenticated;
drop policy if exists shop_commission_settings_read on public.shop_commission_settings;
create policy shop_commission_settings_read on public.shop_commission_settings for select to authenticated using(true);

create table if not exists public.shop_commission_ledger (
 id uuid primary key default gen_random_uuid(), order_id uuid not null unique references public.shop_orders(id) on delete restrict,
 seller_id uuid not null references public.shop_sellers(user_id) on delete restrict, order_number bigint not null,
 product_subtotal_bdt numeric(12,2) not null check(product_subtotal_bdt>=0),
 commission_percent numeric(5,2) not null check(commission_percent between 0 and 30),
 commission_bdt numeric(12,2) not null check(commission_bdt>=0), created_at timestamptz not null default now()
);
create index if not exists shop_commission_ledger_seller_idx on public.shop_commission_ledger(seller_id,created_at desc);
alter table public.shop_commission_ledger enable row level security;
revoke all on public.shop_commission_ledger from anon,authenticated;
grant select on public.shop_commission_ledger to authenticated;
drop policy if exists shop_commission_ledger_read on public.shop_commission_ledger;
create policy shop_commission_ledger_read on public.shop_commission_ledger for select to authenticated using(seller_id=auth.uid() or public.is_sastify_owner());

create table if not exists public.shop_commission_payments (
 id uuid primary key default gen_random_uuid(), seller_id uuid not null references public.shop_sellers(user_id) on delete restrict,
 amount_bdt numeric(12,2) not null check(amount_bdt>0), payment_method text not null check(payment_method in ('bkash','nagad','rocket')),
 sender_number text not null check(length(trim(sender_number)) between 8 and 20),
 transaction_id text not null check(length(trim(transaction_id)) between 5 and 100),
 status text not null default 'pending' check(status in ('pending','confirmed','rejected')),
 admin_note text, reviewed_by uuid references auth.users(id), reviewed_at timestamptz, created_at timestamptz not null default now()
);
create index if not exists shop_commission_payments_seller_idx on public.shop_commission_payments(seller_id,created_at desc);
create index if not exists shop_commission_payments_status_idx on public.shop_commission_payments(status,created_at desc);
alter table public.shop_commission_payments enable row level security;
revoke all on public.shop_commission_payments from anon,authenticated;
grant select on public.shop_commission_payments to authenticated;
drop policy if exists shop_commission_payments_read on public.shop_commission_payments;
create policy shop_commission_payments_read on public.shop_commission_payments for select to authenticated using(seller_id=auth.uid() or public.is_sastify_owner());

-- Commission is based on product subtotal only; delivery charge is excluded.
create or replace function public.shop_record_delivered_commission()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_subtotal numeric(12,2); v_rate numeric(5,2);
begin
 if new.order_status='delivered' and (new.payment_method='cod' or new.payment_status='confirmed')
 and (tg_op='INSERT' or old.order_status is distinct from new.order_status or old.payment_status is distinct from new.payment_status) then
  select coalesce(sum(i.line_total_bdt),0) into v_subtotal from public.shop_order_items i where i.order_id=new.id;
  select s.commission_percent into v_rate from public.shop_commission_settings s where s.id=true;
  if v_subtotal>0 then
   insert into public.shop_commission_ledger(order_id,seller_id,order_number,product_subtotal_bdt,commission_percent,commission_bdt)
   values(new.id,new.seller_id,new.order_number,v_subtotal,coalesce(v_rate,5),round(v_subtotal*coalesce(v_rate,5)/100,2))
   on conflict(order_id) do nothing;
  end if;
 end if;
 return new;
end; $$;
drop trigger if exists shop_order_commission_after_delivery on public.shop_orders;
create trigger shop_order_commission_after_delivery after insert or update of order_status,payment_status on public.shop_orders
for each row execute function public.shop_record_delivered_commission();

create or replace function public.shop_seller_submit_commission_payment(p_amount_bdt numeric,p_payment_method text,p_sender_number text,p_transaction_id text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); v_due numeric(12,2); v_confirmed numeric(12,2); v_pending numeric(12,2); v_id uuid;
begin
 if actor is null then raise exception 'Please sign in' using errcode='42501'; end if;
 if not exists(select 1 from public.shop_sellers s where s.user_id=actor and s.status='approved') then raise exception 'Approved seller account required'; end if;
 if p_payment_method not in ('bkash','nagad','rocket') then raise exception 'Choose bKash, Nagad or Rocket'; end if;
 if length(trim(coalesce(p_sender_number,'')))<8 or length(trim(coalesce(p_transaction_id,'')))<5 then raise exception 'Enter valid sender number and transaction ID'; end if;
 perform 1 from public.shop_sellers where user_id=actor for update;
 select coalesce(sum(l.commission_bdt),0) into v_due from public.shop_commission_ledger l where l.seller_id=actor;
 select coalesce(sum(p.amount_bdt) filter(where p.status='confirmed'),0),coalesce(sum(p.amount_bdt) filter(where p.status='pending'),0)
 into v_confirmed,v_pending from public.shop_commission_payments p where p.seller_id=actor;
 if p_amount_bdt is null or p_amount_bdt<=0 or p_amount_bdt>round(v_due-v_confirmed-v_pending,2) then
  raise exception 'Payment amount exceeds available commission balance: ৳%',greatest(round(v_due-v_confirmed-v_pending,2),0);
 end if;
 if exists(select 1 from public.shop_commission_payments p where lower(p.transaction_id)=lower(trim(p_transaction_id))) then raise exception 'This transaction ID has already been submitted'; end if;
 insert into public.shop_commission_payments(seller_id,amount_bdt,payment_method,sender_number,transaction_id)
 values(actor,round(p_amount_bdt,2),p_payment_method,trim(p_sender_number),trim(p_transaction_id)) returning id into v_id;
 return jsonb_build_object('success',true,'payment_id',v_id,'status','pending');
end; $$;

create or replace function public.shop_admin_update_commission_settings(p_percent numeric,p_bkash text,p_nagad text,p_rocket text)
returns jsonb language plpgsql security definer set search_path=''
as $$
begin
 if not public.is_sastify_owner() then raise exception 'Owner access required' using errcode='42501'; end if;
 if p_percent is null or p_percent<0 or p_percent>30 then raise exception 'Commission must be between 0 and 30 percent'; end if;
 update public.shop_commission_settings set commission_percent=round(p_percent,2),bkash_number=coalesce(trim(p_bkash),''),nagad_number=coalesce(trim(p_nagad),''),rocket_number=coalesce(trim(p_rocket),''),updated_at=now(),updated_by=auth.uid() where id=true;
 return jsonb_build_object('success',true);
end; $$;

create or replace function public.shop_admin_review_commission_payment(p_payment_id uuid,p_decision text,p_note text default null)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_payment public.shop_commission_payments%rowtype; v_decision text:=lower(trim(p_decision));
begin
 if not public.is_sastify_owner() then raise exception 'Owner access required' using errcode='42501'; end if;
 if v_decision not in ('confirmed','rejected') then raise exception 'Choose confirmed or rejected'; end if;
 select * into v_payment from public.shop_commission_payments where id=p_payment_id for update;
 if not found then raise exception 'Commission payment not found'; end if;
 if v_payment.status<>'pending' then raise exception 'This payment has already been reviewed'; end if;
 update public.shop_commission_payments set status=v_decision,admin_note=nullif(trim(p_note),''),reviewed_by=auth.uid(),reviewed_at=now() where id=p_payment_id;
 return jsonb_build_object('success',true,'status',v_decision,'seller_id',v_payment.seller_id);
end; $$;

revoke all on function public.shop_record_delivered_commission() from public,anon,authenticated;
revoke all on function public.shop_seller_submit_commission_payment(numeric,text,text,text) from public,anon;
revoke all on function public.shop_admin_update_commission_settings(numeric,text,text,text) from public,anon;
revoke all on function public.shop_admin_review_commission_payment(uuid,text,text) from public,anon;
grant execute on function public.shop_seller_submit_commission_payment(numeric,text,text,text) to authenticated;
grant execute on function public.shop_admin_update_commission_settings(numeric,text,text,text) to authenticated;
grant execute on function public.shop_admin_review_commission_payment(uuid,text,text) to authenticated;
comment on table public.shop_commission_ledger is 'Immutable seller commission accruals created once when eligible orders are delivered.';
comment on table public.shop_commission_payments is 'Seller commission remittances submitted for owner verification.';
notify pgrst,'reload schema';
