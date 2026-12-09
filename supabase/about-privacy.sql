-- SASTIFY: persist About visibility settings on public profile rows.
-- Run this once in Supabase SQL Editor.
alter table public.profiles
  add column if not exists about_privacy jsonb not null default '{}'::jsonb;

-- Keep existing rows safe: no privacy values are inferred or made public here.
