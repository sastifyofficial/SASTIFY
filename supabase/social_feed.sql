-- SASTIFY Social Feed foundation
-- Additive migration: does not alter existing auth, profiles, or Shop tables.

create table if not exists public.social_posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references auth.users(id) on delete cascade,
  author_name text not null default 'SASTIFY Member',
  author_avatar text,
  content text not null default '',
  media_url text,
  media_type text check (media_type is null or media_type in ('image','video')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint social_posts_content_length check (char_length(content) <= 5000),
  constraint social_posts_has_content_or_media check (length(trim(content)) > 0 or media_url is not null)
);

create index if not exists social_posts_feed_idx
  on public.social_posts (created_at desc);
create index if not exists social_posts_author_idx
  on public.social_posts (author_id, created_at desc);

alter table public.social_posts enable row level security;
revoke all on public.social_posts from anon;
grant select, insert, update, delete on public.social_posts to authenticated;

drop policy if exists social_posts_read_authenticated on public.social_posts;
create policy social_posts_read_authenticated
on public.social_posts for select to authenticated
using (true);

drop policy if exists social_posts_insert_own on public.social_posts;
create policy social_posts_insert_own
on public.social_posts for insert to authenticated
with check (author_id = auth.uid());

drop policy if exists social_posts_update_own on public.social_posts;
create policy social_posts_update_own
on public.social_posts for update to authenticated
using (author_id = auth.uid())
with check (author_id = auth.uid());

drop policy if exists social_posts_delete_own on public.social_posts;
create policy social_posts_delete_own
on public.social_posts for delete to authenticated
using (author_id = auth.uid());

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'social-media',
  'social-media',
  true,
  52428800,
  array['image/jpeg','image/png','image/webp','image/gif','video/mp4','video/webm','video/quicktime']
)
on conflict (id) do update
set public = true,
    file_size_limit = 52428800,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists social_media_public_read on storage.objects;
create policy social_media_public_read
on storage.objects for select to public
using (bucket_id = 'social-media');

drop policy if exists social_media_upload_own on storage.objects;
create policy social_media_upload_own
on storage.objects for insert to authenticated
with check (
  bucket_id = 'social-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists social_media_update_own on storage.objects;
create policy social_media_update_own
on storage.objects for update to authenticated
using (
  bucket_id = 'social-media'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'social-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists social_media_delete_own on storage.objects;
create policy social_media_delete_own
on storage.objects for delete to authenticated
using (
  bucket_id = 'social-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

notify pgrst, 'reload schema';

select
  to_regclass('public.social_posts') as social_posts_table,
  (select count(*) from storage.buckets where id = 'social-media') as social_media_bucket;
