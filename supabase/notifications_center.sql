-- SASTIFY in-app notification center (web + installed PWA/app).
-- Run this file once in Supabase SQL Editor after reviewing the project backup.
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references auth.users(id) on delete cascade,
  actor_id uuid references auth.users(id) on delete set null,
  actor_name text,
  shop_name text,
  type text not null default 'general',
  title text not null,
  body text not null default '',
  target_url text not null default '/',
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists notifications_recipient_created_idx
  on public.notifications(recipient_id, created_at desc);
create index if not exists notifications_recipient_unread_idx
  on public.notifications(recipient_id, is_read, created_at desc);
alter table public.notifications enable row level security;
drop policy if exists "Members read their notifications" on public.notifications;
create policy "Members read their notifications"
  on public.notifications for select to authenticated
  using (recipient_id = auth.uid());
drop policy if exists "Members update their notification read state" on public.notifications;
create policy "Members update their notification read state"
  on public.notifications for update to authenticated
  using (recipient_id = auth.uid())
  with check (recipient_id = auth.uid());
revoke all on public.notifications from anon;
revoke insert, delete on public.notifications from authenticated;
grant select, update on public.notifications to authenticated;
-- Inserts are intentionally reserved for trusted backend/service-role code.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
exception when undefined_object then
  raise notice 'supabase_realtime publication is not available; polling still works.';
end $$;
