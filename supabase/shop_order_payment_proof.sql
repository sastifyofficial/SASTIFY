-- SASTIFY buyer checkout payment proof
-- Run once in Supabase SQL Editor after shop_manual_payments.sql.
-- Adds a private proof bucket and screenshot path without deleting existing orders.

alter table public.shop_payment_submissions
  add column if not exists screenshot_path text;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('shop-order-payments','shop-order-payments',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=false,file_size_limit=5242880,
  allowed_mime_types=array['image/jpeg','image/png','image/webp'];

drop policy if exists shop_order_payment_proof_upload on storage.objects;
create policy shop_order_payment_proof_upload
on storage.objects for insert to authenticated
with check(
  bucket_id='shop-order-payments'
  and (storage.foldername(name))[1]=auth.uid()::text
);

drop policy if exists shop_order_payment_proof_read on storage.objects;
create policy shop_order_payment_proof_read
on storage.objects for select to authenticated
using(
  bucket_id='shop-order-payments'
  and (
    (storage.foldername(name))[1]=auth.uid()::text
    or public.is_sastify_owner()
    or exists(
      select 1 from public.shop_payment_submissions ps
      join public.shop_orders o on o.id=ps.order_id
      where ps.screenshot_path=name and o.seller_id=auth.uid()
    )
  )
);

drop function if exists public.shop_submit_payment(uuid,text,text);
create or replace function public.shop_submit_payment(
  p_order_id uuid,
  p_sender_number text,
  p_transaction_id text,
  p_screenshot_path text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.shop_orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Login required' using errcode='42501'; end if;
  if length(trim(coalesce(p_sender_number,''))) < 8 then raise exception 'Enter a valid sender number'; end if;
  if length(trim(coalesce(p_transaction_id,''))) < 4 then raise exception 'Enter a valid transaction ID'; end if;
  if p_screenshot_path is null or p_screenshot_path not like auth.uid()::text || '/%' then
    raise exception 'Upload your payment screenshot first';
  end if;
  select * into v_order from public.shop_orders
  where id=p_order_id and buyer_id=auth.uid() for update;
  if not found then raise exception 'Order not found' using errcode='42501'; end if;
  if v_order.payment_method='cod' then raise exception 'Cash on Delivery does not need payment proof'; end if;
  if v_order.payment_status in ('confirmed','rejected') then raise exception 'This payment has already been reviewed'; end if;

  insert into public.shop_payment_submissions(order_id,buyer_id,sender_number,transaction_id,screenshot_path,status)
  values(v_order.id,auth.uid(),trim(p_sender_number),trim(p_transaction_id),p_screenshot_path,'submitted')
  on conflict(order_id) do update set
    sender_number=excluded.sender_number,
    transaction_id=excluded.transaction_id,
    screenshot_path=excluded.screenshot_path,
    status='submitted';
  update public.shop_orders set payment_status='submitted',updated_at=now() where id=v_order.id;
  return jsonb_build_object('success',true,'order_id',v_order.id,'payment_status','submitted');
end;
$$;
revoke all on function public.shop_submit_payment(uuid,text,text,text) from public,anon;
grant execute on function public.shop_submit_payment(uuid,text,text,text) to authenticated;
notify pgrst,'reload schema';
