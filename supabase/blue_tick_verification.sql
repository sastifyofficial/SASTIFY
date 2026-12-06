-- SASTIFY Blue Tick paid verification workflow
-- Run this file once in Supabase SQL Editor.
create extension if not exists pgcrypto;

alter table public.profiles add column if not exists is_verified boolean not null default false;

create table if not exists public.blue_tick_settings (
  id boolean primary key default true check (id = true),
  application_fee_bdt integer not null default 200 check (application_fee_bdt between 1 and 100000),
  bkash_number text not null default '',
  nagad_number text not null default '',
  rocket_number text not null default '',
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);
insert into public.blue_tick_settings(id) values(true) on conflict(id) do nothing;
alter table public.blue_tick_settings enable row level security;
revoke all on public.blue_tick_settings from anon, authenticated;

create table if not exists public.blue_tick_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  applicant_name text not null check(length(trim(applicant_name)) between 2 and 120),
  id_type text not null check(id_type in ('nid','passport','birth_certificate')),
  id_last4 text not null check(id_last4 ~ '^[0-9A-Za-z]{4,6}$'),
  payment_method text not null check(payment_method in ('bkash','nagad','rocket')),
  transaction_id text not null check(length(trim(transaction_id)) between 5 and 100),
  payment_proof_url text,
  amount_bdt integer not null default 200,
  status text not null default 'pending' check(status in ('pending','approved','rejected')),
  admin_note text,
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists blue_tick_applications_user_created_idx on public.blue_tick_applications(user_id,created_at desc);
create index if not exists blue_tick_applications_status_created_idx on public.blue_tick_applications(status,created_at desc);
alter table public.blue_tick_applications enable row level security;
revoke all on public.blue_tick_applications from anon, authenticated;
grant select on public.blue_tick_applications to authenticated;
drop policy if exists "Applicants read own Blue Tick applications" on public.blue_tick_applications;
create policy "Applicants read own Blue Tick applications" on public.blue_tick_applications
for select to authenticated using(user_id=(select auth.uid()) or public.is_sastify_owner());

create or replace function public.blue_tick_public_settings()
returns jsonb language plpgsql stable security definer set search_path=''
as $$
declare s public.blue_tick_settings%rowtype;
begin
 select * into s from public.blue_tick_settings where id=true;
 return jsonb_build_object('fee',s.application_fee_bdt,'bkash',s.bkash_number,'nagad',s.nagad_number,'rocket',s.rocket_number);
end; $$;

create or replace function public.blue_tick_apply(
 p_applicant_name text,p_id_type text,p_id_last4 text,p_payment_method text,
 p_transaction_id text,p_payment_proof_url text default null
) returns jsonb language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); fee integer; app_id uuid; receiving_number text;
begin
 if actor is null then raise exception 'Please sign in to apply' using errcode='42501'; end if;
 if exists(select 1 from public.blue_tick_applications a where a.user_id=actor and a.status='pending') then
   raise exception 'You already have a pending Blue Tick application';
 end if;
 if exists(select 1 from public.profiles p where p.id=actor and p.is_verified=true) then
   raise exception 'This account is already verified';
 end if;
 select application_fee_bdt into fee from public.blue_tick_settings where id=true;
 if p_payment_method not in ('bkash','nagad','rocket') then raise exception 'Choose a valid payment method'; end if;
 if p_id_type not in ('nid','passport','birth_certificate') then raise exception 'Choose a valid identity document type'; end if;
 insert into public.blue_tick_applications(user_id,applicant_name,id_type,id_last4,payment_method,transaction_id,payment_proof_url,amount_bdt)
 values(actor,trim(p_applicant_name),p_id_type,upper(trim(p_id_last4)),p_payment_method,trim(p_transaction_id),nullif(trim(p_payment_proof_url),''),fee)
 returning id into app_id;
 return jsonb_build_object('success',true,'application_id',app_id,'amount_bdt',fee);
end; $$;

create or replace function public.admin_blue_tick_data()
returns jsonb language plpgsql security definer set search_path=''
as $$
declare s public.blue_tick_settings%rowtype; apps jsonb;
begin
 if not public.is_sastify_owner() then raise exception 'Owner access required' using errcode='42501'; end if;
 select * into s from public.blue_tick_settings where id=true;
 select coalesce(jsonb_agg(to_jsonb(a) order by a.created_at desc),'[]'::jsonb) into apps from public.blue_tick_applications a;
 return jsonb_build_object('settings',jsonb_build_object('fee',s.application_fee_bdt,'bkash',s.bkash_number,'nagad',s.nagad_number,'rocket',s.rocket_number),'applications',apps);
end; $$;

create or replace function public.admin_update_blue_tick_settings(p_fee integer,p_bkash text,p_nagad text,p_rocket text)
returns jsonb language plpgsql security definer set search_path=''
as $$
begin
 if not public.is_sastify_owner() then raise exception 'Owner access required' using errcode='42501'; end if;
 if p_fee not between 1 and 100000 then raise exception 'Invalid application fee'; end if;
 update public.blue_tick_settings set application_fee_bdt=p_fee,bkash_number=coalesce(trim(p_bkash),''),nagad_number=coalesce(trim(p_nagad),''),rocket_number=coalesce(trim(p_rocket),''),updated_at=now(),updated_by=auth.uid() where id=true;
 insert into public.admin_audit_logs(actor_user_id,action,target_table,details) values(auth.uid(),'blue_tick_settings_updated','blue_tick_settings',jsonb_build_object('fee',p_fee));
 return jsonb_build_object('success',true);
end; $$;

create or replace function public.admin_review_blue_tick_application(p_application_id uuid,p_decision text,p_note text default null)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare app public.blue_tick_applications%rowtype; decision text:=lower(trim(p_decision));
begin
 if not public.is_sastify_owner() then raise exception 'Owner access required' using errcode='42501'; end if;
 if decision not in ('approved','rejected') then raise exception 'Choose approve or reject'; end if;
 select * into app from public.blue_tick_applications where id=p_application_id for update;
 if not found then raise exception 'Application not found'; end if;
 if app.status<>'pending' then raise exception 'This application has already been reviewed'; end if;
 update public.blue_tick_applications set status=decision,admin_note=nullif(trim(p_note),''),reviewed_by=auth.uid(),reviewed_at=now() where id=p_application_id;
 update public.profiles set is_verified=(decision='approved') where id=app.user_id;
 insert into public.admin_audit_logs(actor_user_id,action,target_table,target_id,details)
 values(auth.uid(),'blue_tick_application_'||decision,'blue_tick_applications',p_application_id::text,jsonb_build_object('user_id',app.user_id,'transaction_id',app.transaction_id));
 return jsonb_build_object('success',true,'status',decision,'user_id',app.user_id);
end; $$;

revoke all on function public.blue_tick_public_settings() from public;
revoke all on function public.blue_tick_apply(text,text,text,text,text,text) from public;
revoke all on function public.admin_blue_tick_data() from public;
revoke all on function public.admin_update_blue_tick_settings(integer,text,text,text) from public;
revoke all on function public.admin_review_blue_tick_application(uuid,text,text) from public;
grant execute on function public.blue_tick_public_settings() to authenticated;
grant execute on function public.blue_tick_apply(text,text,text,text,text,text) to authenticated;
grant execute on function public.admin_blue_tick_data() to authenticated;
grant execute on function public.admin_update_blue_tick_settings(integer,text,text,text) to authenticated;
grant execute on function public.admin_review_blue_tick_application(uuid,text,text) to authenticated;

comment on table public.blue_tick_applications is 'Paid SASTIFY Blue Tick applications; approval is owner-only.';
notify pgrst,'reload schema';
