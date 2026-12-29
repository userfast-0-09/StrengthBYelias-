-- Auth can write the user, admin-controlled app_metadata and confirmation in
-- consecutive statements of one transaction. Validate the final state before
-- commit and provision the recovery digest atomically. Never trust user_metadata.
drop trigger pt_invitation_required on auth.users;
drop trigger pt_personal_key on auth.users;
drop function pt_data.init_personal_key();
create or replace function pt_data.invite_only() returns trigger
language plpgsql security definer set search_path='' as $$
declare member auth.users%rowtype;
begin
  select * into member from auth.users where id=new.id;
  if not found then return null; end if;
  if member.email_confirmed_at is not null then
    if member.raw_app_meta_data->>'sbe_account'='personal' and
       member.email ~ '^[a-z][a-z0-9_-]{3,30}@members[.]strenghtbyelias[.]invalid$' and
       member.raw_app_meta_data->>'sbe_initial_digest' ~ '^[a-f0-9]{64}$' and
       not exists(select from public.pt_coach_aliases where handle=split_part(member.email,'@',1)) and
       not exists(select from pt_data.admins where user_id=member.id) and
       not exists(select from pt_data.client_accounts where user_id=member.id) then
      insert into pt_data.recovery_keys(member,digest) values(member.id,member.raw_app_meta_data->>'sbe_initial_digest');
      return null;
    end if;
    -- The existing invite triggers must have verified the email, token,
    -- expiration and single-use claim for exactly this new user.
    if lower(member.email) not like '%@members.strenghtbyelias.invalid' and
       member.raw_app_meta_data->>'sbe_account' is distinct from 'personal' and (
      (member.raw_app_meta_data->>'pt_admin_invitation' ~ '^[a-f0-9]{64}$' and
       exists(select from pt_data.admins where user_id=member.id)) or
      (member.raw_app_meta_data->>'pt_client_invitation' ~ '^[a-f0-9]{64}$' and
       exists(select from pt_data.client_accounts where user_id=member.id))
    ) then return null; end if;
  end if;
  raise insufficient_privilege using message='Use a valid registration or invitation';
end $$;
create constraint trigger pt_invitation_required after insert on auth.users
  deferrable initially deferred for each row execute function pt_data.invite_only();
notify pgrst,'reload schema';
