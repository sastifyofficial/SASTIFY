-- SASTIFY post reports. Run once in Supabase SQL Editor.
create table if not exists public.social_post_reports (
 id uuid primary key default gen_random_uuid(),
 post_id uuid not null references public.social_posts(id) on delete cascade,
 reporter_id uuid not null references auth.users(id) on delete cascade,
 reported_user_id uuid references auth.users(id) on delete set null,
 reason text not null check (char_length(trim(reason)) between 2 and 1000),
 created_at timestamptz not null default now(),
 status text not null default 'pending' check (status in ('pending','reviewed','dismissed','actioned')),
 unique(post_id,reporter_id)
);
alter table public.social_post_reports enable row level security;
revoke all on public.social_post_reports from anon;
grant select,insert on public.social_post_reports to authenticated;
drop policy if exists social_post_reports_insert_own on public.social_post_reports;
create policy social_post_reports_insert_own on public.social_post_reports for insert to authenticated with check (reporter_id=auth.uid());
drop policy if exists social_post_reports_read_own on public.social_post_reports;
create policy social_post_reports_read_own on public.social_post_reports for select to authenticated using (reporter_id=auth.uid());
notify pgrst,'reload schema';
