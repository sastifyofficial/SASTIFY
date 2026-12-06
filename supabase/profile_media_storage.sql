-- SASTIFY profile and cover image storage
-- Run this once in Supabase SQL Editor.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('avatars','avatars',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=true,file_size_limit=5242880,allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists sastify_avatars_public_read on storage.objects;
create policy sastify_avatars_public_read on storage.objects
for select to public using (bucket_id='avatars');

drop policy if exists sastify_avatars_upload_own on storage.objects;
create policy sastify_avatars_upload_own on storage.objects
for insert to authenticated with check (bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists sastify_avatars_update_own on storage.objects;
create policy sastify_avatars_update_own on storage.objects
for update to authenticated using (bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text)
with check (bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists sastify_avatars_delete_own on storage.objects;
create policy sastify_avatars_delete_own on storage.objects
for delete to authenticated using (bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);

-- Cover images use the social-media bucket; ensure it exists and permits image uploads.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('social-media','social-media',true,52428800,array['image/jpeg','image/png','image/webp','image/gif','video/mp4','video/webm','video/quicktime'])
on conflict (id) do update set public=true,file_size_limit=52428800,allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists sastify_profile_media_public_read on storage.objects;
create policy sastify_profile_media_public_read on storage.objects
for select to public using (bucket_id='social-media');

drop policy if exists sastify_profile_media_upload_own on storage.objects;
create policy sastify_profile_media_upload_own on storage.objects
for insert to authenticated with check (bucket_id='social-media' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists sastify_profile_media_update_own on storage.objects;
create policy sastify_profile_media_update_own on storage.objects
for update to authenticated using (bucket_id='social-media' and (storage.foldername(name))[1]=auth.uid()::text)
with check (bucket_id='social-media' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists sastify_profile_media_delete_own on storage.objects;
create policy sastify_profile_media_delete_own on storage.objects
for delete to authenticated using (bucket_id='social-media' and (storage.foldername(name))[1]=auth.uid()::text);
