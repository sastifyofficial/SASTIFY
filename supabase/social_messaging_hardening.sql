-- SASTIFY Social messaging hardening
-- Run once in Supabase SQL Editor after social_friends_messenger.sql.
-- Restricts conversation creation to accepted friends and exposes safe RPCs for chat.

create or replace function public.social_get_or_create_conversation(p_other_user_id uuid)
returns public.social_conversations
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_me uuid := auth.uid();
  v_one uuid;
  v_two uuid;
  v_row public.social_conversations;
begin
  if v_me is null then
    raise exception 'Authentication required';
  end if;
  if p_other_user_id is null or p_other_user_id = v_me then
    raise exception 'Invalid chat participant';
  end if;
  if not exists (
    select 1 from public.social_friend_requests f
    where f.status = 'accepted'
      and ((f.sender_id = v_me and f.receiver_id = p_other_user_id)
        or (f.sender_id = p_other_user_id and f.receiver_id = v_me))
  ) then
    raise exception 'You can only message an accepted friend';
  end if;

  v_one := least(v_me, p_other_user_id);
  v_two := greatest(v_me, p_other_user_id);
  insert into public.social_conversations(member_one, member_two)
  values (v_one, v_two)
  on conflict (member_one, member_two)
  do update set member_one = excluded.member_one
  returning * into v_row;
  return v_row;
end;
$$;

create or replace function public.social_mark_messages_read(p_conversation_id uuid)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_me uuid := auth.uid();
  v_count integer := 0;
begin
  if v_me is null then
    raise exception 'Authentication required';
  end if;
  if not exists (
    select 1 from public.social_conversations c
    where c.id = p_conversation_id and v_me in (c.member_one, c.member_two)
  ) then
    raise exception 'Conversation not found';
  end if;

  update public.social_messages m
     set read_at = now()
   where m.conversation_id = p_conversation_id
     and m.sender_id <> v_me
     and m.read_at is null;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- Clients can no longer mutate message bodies/read timestamps directly.
drop policy if exists social_messages_update_member on public.social_messages;
revoke update on public.social_messages from authenticated;
grant select, insert on public.social_messages to authenticated;

-- Conversation rows are created only through the friendship-checked RPC.
drop policy if exists social_conversations_create_member on public.social_conversations;
revoke insert on public.social_conversations from authenticated;
grant select on public.social_conversations to authenticated;

revoke all on function public.social_get_or_create_conversation(uuid) from public, anon;
revoke all on function public.social_mark_messages_read(uuid) from public, anon;
grant execute on function public.social_get_or_create_conversation(uuid) to authenticated;
grant execute on function public.social_mark_messages_read(uuid) to authenticated;

notify pgrst, 'reload schema';
