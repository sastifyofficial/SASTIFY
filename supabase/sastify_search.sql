-- SASTIFY unified Social + Shop search
-- Returns only public profile fields and approved marketplace products.
create or replace function public.sastify_search(p_query text)
returns table (
  id uuid,
  result_type text,
  title text,
  subtitle text,
  image_url text,
  target_url text
)
language sql
stable
security definer
set search_path = public, auth
as $$
  with q as (
    select '%' || left(trim(coalesce(p_query, '')), 80) || '%' as pattern
  ),
  people as (
    select
      p.id,
      'person'::text as result_type,
      coalesce(nullif(to_jsonb(p)->>'full_name',''), nullif(to_jsonb(p)->>'name',''), nullif(to_jsonb(p)->>'username',''), 'SASTIFY Member') as title,
      case when nullif(to_jsonb(p)->>'username','') is not null then '@' || (to_jsonb(p)->>'username') else 'SASTIFY member' end as subtitle,
      coalesce(nullif(to_jsonb(p)->>'avatar_url',''), nullif(to_jsonb(p)->>'profile_photo_url',''), nullif(to_jsonb(p)->>'profile_image_url','')) as image_url,
      '/member.html?id=' || p.id::text as target_url
    from public.profiles p, q
    where length(trim(coalesce(p_query,''))) > 0
      and p.id <> auth.uid()
      and coalesce(to_jsonb(p)->>'full_name','') ilike q.pattern
        or (length(trim(coalesce(p_query,''))) > 0 and p.id <> auth.uid() and coalesce(to_jsonb(p)->>'username','') ilike q.pattern)
  ),
  products as (
    select
      p.id,
      'product'::text as result_type,
      coalesce(nullif(to_jsonb(p)->>'title',''), 'SASTIFY Product') as title,
      '৳' || coalesce(to_jsonb(p)->>'price_bdt','') as subtitle,
      nullif(to_jsonb(p)->>'image_url','') as image_url,
      '/product.html?id=' || p.id::text as target_url
    from public.shop_products p, q
    where length(trim(coalesce(p_query,''))) > 0
      and to_jsonb(p)->>'status' = 'approved'
      and (coalesce(to_jsonb(p)->>'title','') ilike q.pattern
        or coalesce(to_jsonb(p)->>'description','') ilike q.pattern)
  )
  select * from people
  union all
  select * from products
  limit 60;
$$;

revoke all on function public.sastify_search(text) from public;
grant execute on function public.sastify_search(text) to authenticated;
notify pgrst, 'reload schema';
