-- SASTIFY owner-managed notification sound settings
-- Run once in Supabase SQL Editor after admin_setup.sql has created is_sastify_owner().

create table if not exists public.sastify_sound_settings (
  key text primary key check (key in ('letter','chess')),
  public_url text not null,
  updated_at timestamptz not null default now()
);

alter table public.sastify_sound_settings enable row level security;

drop policy if exists "Public can read SASTIFY sound URLs" on public.sastify_sound_settings;
create policy "Public can read SASTIFY sound URLs"
  on public.sastify_sound_settings for select
  to anon, authenticated
  using (true);

drop policy if exists "Owner manages SASTIFY sound URLs" on public.sastify_sound_settings;
create policy "Owner manages SASTIFY sound URLs"
  on public.sastify_sound_settings for all
  to authenticated
  using (public.is_sastify_owner())
  with check (public.is_sastify_owner());

grant select on public.sastify_sound_settings to anon, authenticated;
grant insert, update, delete on public.sastify_sound_settings to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('sastify-sounds', 'sastify-sounds', true, 5242880, array['audio/mpeg','audio/mp3','audio/wav','audio/ogg','audio/webm','audio/mp4'])
on conflict (id) do update
set public = true, file_size_limit = 5242880,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Owner uploads SASTIFY notification sounds" on storage.objects;
create policy "Owner uploads SASTIFY notification sounds"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'sastify-sounds' and public.is_sastify_owner());

drop policy if exists "Owner updates SASTIFY notification sounds" on storage.objects;
create policy "Owner updates SASTIFY notification sounds"
  on storage.objects for update to authenticated
  using (bucket_id = 'sastify-sounds' and public.is_sastify_owner())
  with check (bucket_id = 'sastify-sounds' and public.is_sastify_owner());

drop policy if exists "Owner deletes SASTIFY notification sounds" on storage.objects;
create policy "Owner deletes SASTIFY notification sounds"
  on storage.objects for delete to authenticated
  using (bucket_id = 'sastify-sounds' and public.is_sastify_owner());

drop policy if exists "Public reads SASTIFY notification sounds" on storage.objects;
create policy "Public reads SASTIFY notification sounds"
  on storage.objects for select to public
  using (bucket_id = 'sastify-sounds');

notify pgrst, 'reload schema';
