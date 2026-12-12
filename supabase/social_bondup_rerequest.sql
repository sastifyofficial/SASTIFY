-- SASTIFY BondUp re-request fix.
-- Allows a member to send a fresh request after an earlier request was declined/cancelled.
-- Existing pending or accepted relationships are returned unchanged.
create or replace function public.social_send_bondup(p_receiver_id uuid)
returns public.social_friend_requests
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_me uuid := auth.uid();
  v_row public.social_friend_requests;
begin
  if v_me is null then raise exception 'Authentication required'; end if;
  if p_receiver_id is null or p_receiver_id = v_me then raise exception 'Invalid BondUp recipient'; end if;

  select * into v_row
    from public.social_friend_requests
   where (sender_id = v_me and receiver_id = p_receiver_id)
      or (sender_id = p_receiver_id and receiver_id = v_me)
   for update;

  if found then
    if v_row.status in ('pending','accepted') then
      return v_row;
    end if;
    update public.social_friend_requests
       set sender_id = v_me,
           receiver_id = p_receiver_id,
           status = 'pending',
           created_at = now(),
           updated_at = now()
     where id = v_row.id
     returning * into v_row;
    return v_row;
  end if;

  insert into public.social_friend_requests(sender_id,receiver_id,status)
  values(v_me,p_receiver_id,'pending')
  returning * into v_row;
  return v_row;
end;
$$;

revoke all on function public.social_send_bondup(uuid) from public, anon;
grant execute on function public.social_send_bondup(uuid) to authenticated;
notify pgrst, 'reload schema';
