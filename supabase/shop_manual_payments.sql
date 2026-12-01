-- SASTIFY Shop manual payment workflow
-- Run after shop_foundation.sql and shop_privacy_hardening.sql.

create or replace function public.shop_get_payment_details(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_result jsonb;
begin
  if auth.uid() is null then raise exception 'Login required' using errcode='42501'; end if;
  select jsonb_build_object(
    'order_id',o.id,
    'order_number',o.order_number,
    'payment_method',o.payment_method,
    'seller_name',s.shop_name,
    'bkash_number',s.bkash_number,
    'nagad_number',s.nagad_number,
    'rocket_number',s.rocket_number
  ) into v_result
  from public.shop_orders o
  join public.shop_sellers s on s.user_id=o.seller_id
  where o.id=p_order_id and (o.buyer_id=auth.uid() or o.seller_id=auth.uid() or public.is_sastify_owner());
  if v_result is null then raise exception 'Order not found or access denied' using errcode='42501'; end if;
  return v_result;
end;
$$;
revoke all on function public.shop_get_payment_details(uuid) from public;
grant execute on function public.shop_get_payment_details(uuid) to authenticated;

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
  if v_order.payment_method='cod' then raise exception 'Cash on Delivery does not need a transaction ID'; end if;
  if v_order.payment_status in ('confirmed','rejected') then raise exception 'This payment has already been reviewed'; end if;
  insert into public.shop_payment_submissions(order_id,buyer_id,sender_number,transaction_id,status)
  values(v_order.id,auth.uid(),trim(p_sender_number),trim(p_transaction_id),'submitted')
  on conflict(order_id) do update set sender_number=excluded.sender_number,transaction_id=excluded.transaction_id,status='submitted';
  update public.shop_orders set payment_status='submitted',updated_at=now() where id=v_order.id;
  return jsonb_build_object('success',true,'order_id',v_order.id,'payment_status','submitted');
end;
$$;
revoke all on function public.shop_submit_payment(uuid,text,text) from public;
grant execute on function public.shop_submit_payment(uuid,text,text) to authenticated;

create or replace function public.shop_review_payment(
  p_order_id uuid,
  p_new_status text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.shop_orders%rowtype;
  v_status text := lower(trim(p_new_status));
begin
  if auth.uid() is null then raise exception 'Login required' using errcode='42501'; end if;
  if v_status not in ('confirmed','rejected') then raise exception 'Invalid payment status'; end if;
  select * into v_order from public.shop_orders where id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.seller_id<>auth.uid() and not public.is_sastify_owner() then
    raise exception 'Only the seller or Owner can review payment' using errcode='42501';
  end if;
  update public.shop_payment_submissions set status=v_status where order_id=p_order_id;
  update public.shop_orders set payment_status=v_status,updated_at=now() where id=p_order_id;
  return jsonb_build_object('success',true,'order_id',p_order_id,'payment_status',v_status);
end;
$$;
revoke all on function public.shop_review_payment(uuid,text) from public;
grant execute on function public.shop_review_payment(uuid,text) to authenticated;

notify pgrst, 'reload schema';
select
 to_regprocedure('public.shop_get_payment_details(uuid)') as payment_details_rpc,
 to_regprocedure('public.shop_submit_payment(uuid,text,text)') as submit_payment_rpc,
 to_regprocedure('public.shop_review_payment(uuid,text)') as review_payment_rpc;
