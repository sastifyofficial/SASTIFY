-- SASTIFY Social friends + direct messaging foundation
create table if not exists public.social_friend_requests (
 id uuid primary key default gen_random_uuid(),
 sender_id uuid not null references auth.users(id) on delete cascade,
 receiver_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'pending' check(status in ('pending','accepted','declined','cancelled')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint social_friend_requests_no_self check(sender_id <> receiver_id),
 constraint social_friend_requests_unique_pair unique(sender_id,receiver_id)
);
create index if not exists social_friend_requests_receiver_idx on public.social_friend_requests(receiver_id,status,created_at desc);
create index if not exists social_friend_requests_sender_idx on public.social_friend_requests(sender_id,status,created_at desc);
alter table public.social_friend_requests enable row level security;
drop policy if exists social_friend_requests_read_participant on public.social_friend_requests;
create policy social_friend_requests_read_participant on public.social_friend_requests for select to authenticated using(sender_id=auth.uid() or receiver_id=auth.uid());
drop policy if exists social_friend_requests_send_own on public.social_friend_requests;
create policy social_friend_requests_send_own on public.social_friend_requests for insert to authenticated with check(sender_id=auth.uid() and status='pending');
drop policy if exists social_friend_requests_update_participant on public.social_friend_requests;
create policy social_friend_requests_update_participant on public.social_friend_requests for update to authenticated using(sender_id=auth.uid() or receiver_id=auth.uid()) with check((sender_id=auth.uid() and status in ('pending','cancelled')) or (receiver_id=auth.uid() and status in ('accepted','declined')));
grant select,insert,update,delete on public.social_friend_requests to authenticated;
drop policy if exists social_friend_requests_remove_accepted on public.social_friend_requests;
create policy social_friend_requests_remove_accepted on public.social_friend_requests for delete to authenticated using(status='accepted' and (sender_id=auth.uid() or receiver_id=auth.uid()));
revoke all on public.social_friend_requests from anon;

create table if not exists public.social_conversations (
 id uuid primary key default gen_random_uuid(),
 member_one uuid not null references auth.users(id) on delete cascade,
 member_two uuid not null references auth.users(id) on delete cascade,
 created_at timestamptz not null default now(),
 constraint social_conversations_distinct_members check(member_one <> member_two),
 constraint social_conversations_pair_order check(member_one::text < member_two::text),
 constraint social_conversations_unique_pair unique(member_one,member_two)
);
alter table public.social_conversations enable row level security;
drop policy if exists social_conversations_read_member on public.social_conversations;
create policy social_conversations_read_member on public.social_conversations for select to authenticated using(auth.uid() in (member_one,member_two));
drop policy if exists social_conversations_create_member on public.social_conversations;
create policy social_conversations_create_member on public.social_conversations for insert to authenticated with check(auth.uid() in (member_one,member_two));
grant select,insert on public.social_conversations to authenticated;
revoke all on public.social_conversations from anon;

create table if not exists public.social_messages (
 id uuid primary key default gen_random_uuid(),
 conversation_id uuid not null references public.social_conversations(id) on delete cascade,
 sender_id uuid not null references auth.users(id) on delete cascade,
 body text not null check(char_length(body) between 1 and 5000),
 created_at timestamptz not null default now(),
 read_at timestamptz
);
create index if not exists social_messages_conversation_idx on public.social_messages(conversation_id,created_at);
alter table public.social_messages enable row level security;
drop policy if exists social_messages_read_member on public.social_messages;
create policy social_messages_read_member on public.social_messages for select to authenticated using(exists(select 1 from public.social_conversations c where c.id=conversation_id and auth.uid() in(c.member_one,c.member_two)));
drop policy if exists social_messages_send_member on public.social_messages;
create policy social_messages_send_member on public.social_messages for insert to authenticated with check(sender_id=auth.uid() and exists(select 1 from public.social_conversations c where c.id=conversation_id and auth.uid() in(c.member_one,c.member_two)));
drop policy if exists social_messages_update_member on public.social_messages;
create policy social_messages_update_member on public.social_messages for update to authenticated using(exists(select 1 from public.social_conversations c where c.id=conversation_id and auth.uid() in(c.member_one,c.member_two))) with check(exists(select 1 from public.social_conversations c where c.id=conversation_id and auth.uid() in(c.member_one,c.member_two)));
grant select,insert,update on public.social_messages to authenticated;
revoke all on public.social_messages from anon;
do $$ begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime') then
  alter publication supabase_realtime add table public.social_messages;
 end if;
exception when duplicate_object then null; end $$;
notify pgrst,'reload schema';
