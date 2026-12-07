-- SASTIFY persistent post reactions and comments
-- Run once in Supabase SQL Editor. Additive migration; leaves existing posts untouched.

create table if not exists public.social_post_reactions (
  post_id uuid not null references public.social_posts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  reaction_type text not null check (reaction_type in ('Like','Love','Care','Haha','Wow','Sad','Angry')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create index if not exists social_post_reactions_post_idx
  on public.social_post_reactions(post_id);

alter table public.social_post_reactions enable row level security;
revoke all on public.social_post_reactions from anon;
grant select, insert, update, delete on public.social_post_reactions to authenticated;

drop policy if exists social_post_reactions_read on public.social_post_reactions;
create policy social_post_reactions_read
on public.social_post_reactions for select to authenticated
using (true);

drop policy if exists social_post_reactions_insert_own on public.social_post_reactions;
create policy social_post_reactions_insert_own
on public.social_post_reactions for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists social_post_reactions_update_own on public.social_post_reactions;
create policy social_post_reactions_update_own
on public.social_post_reactions for update to authenticated
using (user_id = auth.uid())
with check (user_id = auth.uid());

drop policy if exists social_post_reactions_delete_own on public.social_post_reactions;
create policy social_post_reactions_delete_own
on public.social_post_reactions for delete to authenticated
using (user_id = auth.uid());

create table if not exists public.social_post_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.social_posts(id) on delete cascade,
  author_id uuid not null references auth.users(id) on delete cascade,
  author_name text not null default 'SASTIFY Member',
  author_avatar text,
  content text not null check (char_length(trim(content)) between 1 and 2000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists social_post_comments_post_idx
  on public.social_post_comments(post_id, created_at asc);

alter table public.social_post_comments enable row level security;
revoke all on public.social_post_comments from anon;
grant select, insert, update, delete on public.social_post_comments to authenticated;

drop policy if exists social_post_comments_read on public.social_post_comments;
create policy social_post_comments_read
on public.social_post_comments for select to authenticated
using (true);

drop policy if exists social_post_comments_insert_own on public.social_post_comments;
create policy social_post_comments_insert_own
on public.social_post_comments for insert to authenticated
with check (author_id = auth.uid());

drop policy if exists social_post_comments_update_own on public.social_post_comments;
create policy social_post_comments_update_own
on public.social_post_comments for update to authenticated
using (author_id = auth.uid())
with check (author_id = auth.uid());

drop policy if exists social_post_comments_delete_own on public.social_post_comments;
create policy social_post_comments_delete_own
on public.social_post_comments for delete to authenticated
using (author_id = auth.uid());

notify pgrst, 'reload schema';

select
  to_regclass('public.social_post_reactions') as social_post_reactions_table,
  to_regclass('public.social_post_comments') as social_post_comments_table;
