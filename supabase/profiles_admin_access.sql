-- Allow the authenticated Owner session to read member profiles in Admin.
-- Existing member RLS policies are preserved; RLS remains enabled.
grant select on table public.profiles to authenticated;

drop policy if exists "SASTIFY owner can read profiles" on public.profiles;
create policy "SASTIFY owner can read profiles"
on public.profiles
for select
to authenticated
using (public.is_sastify_owner());

notify pgrst, 'reload schema';

-- Verify grant and Owner policy.
select grantee, privilege_type
from information_schema.role_table_grants
where table_schema = 'public'
  and table_name = 'profiles'
  and grantee = 'authenticated'
  and privilege_type = 'SELECT';

select policyname, cmd, roles
from pg_policies
where schemaname = 'public'
  and tablename = 'profiles'
  and policyname = 'SASTIFY owner can read profiles';
