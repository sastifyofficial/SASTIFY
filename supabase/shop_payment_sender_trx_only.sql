-- SASTIFY: payment proof uses sender number + transaction ID only.
-- Run this migration in Supabase SQL Editor. No screenshot is stored or required.

drop function if exists public.shop_submit_payment(uuid,text,text,text);

alter table public.shop_payment_submissions
  drop column if exists screenshot_path;

drop policy if exists shop_order_payment_proof_upload on storage.objects;
drop policy if exists shop_order_payment_proof_read on storage.objects;
delete from storage.objects where bucket_id='shop-order-payments';
delete from storage.buckets where id='shop-order-payments';

create or replace function public.shop_submit_payment(
  p_order_id uuid,
  p_sender_number text,
  p_transaction_id text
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

  select * into v_order from public.shop_orders
  where id=p_order_id and buyer_id=auth.uid() for update;
  if not found then raise exception 'Order not found' using errcode='42501'; end if;
  if v_order.payment_method='cod' then raise exception 'Cash on Delivery does not need payment details'; end if;
  if v_order.payment_status in ('confirmed','rejected') then raise exception 'This payment has already been reviewed'; end if;

  insert into public.shop_payment_submissions(order_id,buyer_id,sender_number,transaction_id,status)
  values(v_order.id,auth.uid(),trim(p_sender_number),trim(p_transaction_id),'submitted')
  on conflict(order_id) do update set
    sender_number=excluded.sender_number,
    transaction_id=excluded.transaction_id,
    status='submitted';

  update public.shop_orders set payment_status='submitted',updated_at=now() where id=v_order.id;
  return jsonb_build_object('success',true,'order_id',v_order.id,'payment_status','submitted');
end;
$$;

revoke all on function public.shop_submit_payment(uuid,text,text) from public,anon;
grant execute on function public.shop_submit_payment(uuid,text,text) to authenticated;
notify pgrst,'reload schema';
