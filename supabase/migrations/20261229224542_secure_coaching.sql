-- No existing account, program, link, message or journal row is removed at deployment.
-- Supabase applies a migration atomically. Use a single transaction on manual installs.
revoke execute on function
  public.pt_client_read(text), pt_data.pt_client_read(text),
  public.pt_client_log(text,text,text,date,text,jsonb), pt_data.pt_client_log(text,text,text,date,text,jsonb),
  public.pt_issue_link(text), pt_data.pt_issue_link(text)
from public, anon, authenticated;
-- The portal still uses its private server-side log implementation, never a URL token.
do $$
declare r record;
begin
  for r in select p.oid::regprocedure as proc from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname in ('public','pt_data') and p.proname in
    ('pt_member_program','pt_member_record','pt_portal_login','member_program','member_record','portal_login','pt_register_gate')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated, service_role',r.proc);
  end loop;
  for r in select c.oid::regclass as tbl from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relname in ('pt_members','pt_messages','pt_food_log','pt_meals')
  loop
    execute format('revoke all on table %s from public, anon, authenticated',r.tbl);
  end loop;
end $$;

-- Public self-service accounts have a private diary only. Trusted app_metadata
-- is set by the registration service, never by the client. Coach/customer
-- invitations are still checked by the existing one-time claim triggers.
create function pt_data.invite_only() returns trigger language plpgsql security definer set search_path='' as $$
begin
  if new.raw_app_meta_data->>'sbe_account'='personal' and
     coalesce(new.raw_app_meta_data->>'sbe_initial_digest','') ~ '^[0-9a-f]{64}$' and
     new.email ~ '^[a-z][a-z0-9_-]{3,30}@members[.]strenghtbyelias[.]invalid$' and
     not exists(select from public.pt_coach_aliases where handle=split_part(new.email,'@',1)) then
    return new;
  end if;
  if new.raw_app_meta_data->>'sbe_account'='personal' or lower(new.email) like '%@members.strenghtbyelias.invalid' then
    raise insufficient_privilege;
  end if;
  if coalesce(new.raw_app_meta_data->>'pt_admin_invitation','') !~ '^[a-f0-9]{64}$'
     and coalesce(new.raw_app_meta_data->>'pt_client_invitation','') !~ '^[a-f0-9]{64}$' then
    raise insufficient_privilege using message='Use the registration service';
  end if;
  return new;
end $$;
revoke all on function pt_data.invite_only() from public,anon,authenticated;
create trigger pt_invitation_required before insert on auth.users
  for each row execute function pt_data.invite_only();

create table if not exists pt_data.signup_windows (
  window_at timestamptz not null, bucket text not null, attempts integer not null,
  primary key(window_at,bucket)
);
alter table pt_data.signup_windows enable row level security;
revoke all on pt_data.signup_windows from public,anon,authenticated;
grant select,insert,update,delete on pt_data.signup_windows to service_role;
create or replace function public.pt_register_gate(p_bucket text) returns boolean language plpgsql
security invoker set search_path='' as $$
declare n int; h timestamptz:=date_trunc('hour',now());
begin
 if p_bucket is null or p_bucket !~ '^[a-f0-9]{64}$' then return false; end if;
 delete from pt_data.signup_windows where window_at<h-interval '2 hours';
 insert into pt_data.signup_windows values(h,'global',1) on conflict(window_at,bucket) do update set attempts=pt_data.signup_windows.attempts+1 returning attempts into n;
 if n>100 then return false; end if;
 insert into pt_data.signup_windows values(h,p_bucket,1) on conflict(window_at,bucket) do update set attempts=pt_data.signup_windows.attempts+1 returning attempts into n;
 return n<=12;
end $$;
revoke all on function public.pt_register_gate(text) from public,anon,authenticated;
grant execute on function public.pt_register_gate(text) to service_role;

-- Track a one-time password renewal for the original coaches, never a password.
create table pt_data.renew_password (
  user_id uuid primary key references pt_data.admins(user_id) on delete cascade
);
alter table pt_data.renew_password enable row level security;
revoke all on pt_data.renew_password from public,anon,authenticated;
insert into pt_data.renew_password select user_id from pt_data.admins;
create function pt_data.password_changed() returns trigger language plpgsql security definer set search_path='' as $$
begin
  if new.encrypted_password is distinct from old.encrypted_password and coalesce(new.encrypted_password,'')<>'' then
    delete from pt_data.renew_password where user_id=new.id;
  end if;
  return new;
end $$;
revoke all on function pt_data.password_changed() from public,anon,authenticated;
create trigger pt_password_changed after update of encrypted_password on auth.users
  for each row execute function pt_data.password_changed();

-- No profile data is returned by this preflight. A revoked or expired session
-- cannot continue reading records with a still-unexpired access token.
create function pt_data.session_state() returns text language plpgsql stable security definer set search_path='' as $$
declare
  actor uuid:=auth.uid();
  coach boolean:=exists(select 1 from pt_data.admins where user_id=actor);
  enrolled boolean:=exists(select 1 from auth.mfa_factors where user_id=actor and status='verified' and factor_type='totp');
begin
  if actor is null or not exists(
    select 1 from auth.sessions s where s.user_id=actor and s.id=(auth.jwt()->>'session_id')::uuid
    and (s.not_after is null or s.not_after>now())
  ) then raise insufficient_privilege; end if;

  if coach and not enrolled then return 'enroll'; end if;
  if enrolled and (auth.jwt()->>'aal') is distinct from 'aal2' then return 'verify'; end if;
  if coach and exists(select 1 from pt_data.renew_password where user_id=actor) then return 'renew'; end if;
  if coach then return 'coach'; end if;
  if exists(select from pt_data.client_accounts a where a.user_id=actor and pt_data.client_card(a.client_id) is not null) then return 'client'; end if;
  if exists(select from auth.users u where u.id=actor and u.raw_app_meta_data->>'sbe_account'='personal') then return 'personal'; end if;
  raise insufficient_privilege;
end $$;

create function public.pt_session_state() returns text language sql stable security invoker set search_path=''
as $$ select pt_data.session_state() $$;
revoke all on function pt_data.session_state(),public.pt_session_state() from public,anon,authenticated;
grant execute on function pt_data.session_state(),public.pt_session_state() to authenticated;
create or replace function pt_data.require_admin() returns void language plpgsql stable set search_path='' as $$
begin
  if pt_data.session_state() is distinct from 'coach' then raise insufficient_privilege; end if;
end $$;

create table pt_data.permissions (
  client_id text not null references pt_data.client_accounts(client_id) on delete cascade,
  purpose text not null check(purpose in ('measure','check','nutrition')),
  granted_at timestamptz not null default now(), notice text not null,
  primary key (client_id,purpose)
);
alter table pt_data.permissions enable row level security;
revoke all on pt_data.permissions from public,anon,authenticated;
create function pt_data.purpose(k text) returns text language sql immutable set search_path='' as $$
  select case when k in ('plan','meal','day') then 'nutrition' when k in ('measure','check') then k end
$$;
revoke all on function pt_data.purpose(text) from public,anon,authenticated;
create or replace function pt_data.client_access(p_client text)
returns pt_data.client_accounts
language plpgsql stable set search_path = ''
as $$
declare
  account pt_data.client_accounts;
begin
  if pt_data.session_state() is distinct from (case when p_client is null then 'client' else 'coach' end)
    then raise insufficient_privilege; end if;
  if p_client is null then
    select a.* into account from pt_data.client_accounts as a where a.user_id = auth.uid();
  else
    select a.* into account from pt_data.client_accounts as a
    join pt_data.admins as coach on coach.user_id = a.coach_id
    where a.client_id = p_client and a.coach_id = auth.uid() and a.user_id is not null;
  end if;
  if account.client_id is null or pt_data.client_card(account.client_id) is null then
    raise sqlstate '42501' using message = 'Client account access required';
  end if;
  return account;
end;
$$;
create or replace function pt_data.journal_read(p_after uuid)
returns jsonb language plpgsql stable security definer set search_path=''
as $$
declare
  actor uuid := auth.uid();
  coach boolean := exists(select 1 from pt_data.admins where user_id=actor);
  own_id text;
begin
  if coach then perform pt_data.require_admin(); end if;
  if not coach then own_id := (pt_data.client_access(null)).client_id; end if;
  return jsonb_build_object(
    'client',own_id,
    'permissions',case when p_after is null then coalesce((
      select jsonb_object_agg(client_id,allowed) from (
        select client_id,jsonb_agg(purpose) as allowed from pt_data.permissions
        where (coach or client_id=own_id) and notice='2026-12-30' group by client_id
      ) granted),'{}'::jsonb) end,
    'team',case when coach and p_after is null then
      (select jsonb_agg(u.email order by u.email) from pt_data.admins a join auth.users u on u.id=a.user_id)
    end,
    'links',case when coach and p_after is null then
      (select coalesce(jsonb_object_agg(client_id, case when user_id is not null then 'active'
        when invite_expires_at>now() then 'pending' else 'expired' end),'{}'::jsonb) from pt_data.client_accounts)
    end,
    'items',coalesce((select jsonb_agg(jsonb_build_object(
      'id',j.id,'client',j.client_id,'kind',j.kind,'date',j.day,'p',j.fields,
      'v',j.version,'mine',coalesce(j.author=actor,false),'updated',j.updated_at
    ) order by j.id) from (
      select * from pt_data.journal
      where (p_after is null or id>p_after) and
        (pt_data.purpose(kind) is null or exists(select 1 from pt_data.permissions p
          where p.client_id=journal.client_id and p.purpose=pt_data.purpose(journal.kind) and p.notice='2026-12-30')) and
        (coach or (client_id=own_id and kind in ('plan','event','feedback','check','measure','meal','day','intake')))
      order by id limit 500
    ) j),'[]'::jsonb));
end;
$$;
create or replace function pt_data.journal_write(p_batch jsonb)
returns void language plpgsql security definer set search_path=''
as $$
declare
  actor uuid := auth.uid();
  coach boolean := exists(select 1 from pt_data.admins where user_id=actor);
  own_id text;
  e jsonb; k text; c text; d date; f jsonb; i uuid; v integer;
begin
  if coach then perform pt_data.require_admin(); end if;
  if jsonb_typeof(p_batch) is distinct from 'array' or jsonb_array_length(p_batch) not between 1 and 100 then
    raise invalid_parameter_value;
  end if;
  perform 1 from pt_data.workspace where singleton for share;
  if not coach then
    own_id := (pt_data.client_access(null)).client_id;
    if jsonb_array_length(p_batch)<>1 then raise insufficient_privilege; end if;
  end if;
  for e in select value from jsonb_array_elements(p_batch) loop
    c:=e->>'client'; k:=e->>'kind'; d:=(e->>'date')::date; f:=e->'p';
    i:=(e->>'id')::uuid; v:=(e->>'v')::integer;
    if c is null or k is null or i is null or v is null or d is null or pt_data.client_card(c) is null then
      raise invalid_parameter_value;
    end if;
    if not coach and (own_id is distinct from c or k not in ('check','measure','meal','day','intake')
       or d>(now() at time zone 'Europe/Helsinki')::date+1) then raise insufficient_privilege; end if;
    if coalesce((e->>'remove')::boolean,false) then
      delete from pt_data.journal where id=i and client_id=c and kind=k and version=v and (coach or author=actor);
      if not found then raise sqlstate 'PT409' using message='Stale entry'; end if;
      continue;
    end if;
    if jsonb_typeof(f) is distinct from 'object' or f='{}'::jsonb or exists (
      select 1 from jsonb_each(f) where key !~ '^[a-zA-Z][a-zA-Z0-9]{0,30}$' or
      jsonb_typeof(value)<>'string' or length(value #>> '{}')>2000
    ) then raise invalid_parameter_value; end if;
    if pt_data.purpose(k) is not null then
      perform 1 from pt_data.permissions where client_id=c and purpose=pt_data.purpose(k) and notice='2026-12-30' for share;
      if not found then raise insufficient_privilege using message='Missing consent'; end if;
    end if;
    if v=0 then
      insert into pt_data.journal(id,client_id,author,kind,day,fields) values(i,c,actor,k,d,f);
    else
      update pt_data.journal set day=d,fields=f,version=version+1,updated_at=clock_timestamp()
      where id=i and client_id=c and kind=k and version=v and (coach or author=actor);
      if not found then raise sqlstate 'PT409' using message='Stale entry'; end if;
    end if;
  end loop;
end;
$$;

-- Explicit, separable opt-ins. The member identity always comes from the session.
create function pt_data.set_permission(p_purpose text,p_enabled boolean) returns void
language plpgsql security definer set search_path='' as $$
declare c text:=(pt_data.client_access(null)).client_id;
begin
  if p_enabled is null or p_purpose is null or p_purpose not in ('measure','check','nutrition') then
    raise invalid_parameter_value;
  end if;
  perform 1 from pt_data.workspace where singleton for share;
  perform 1 from pt_data.client_accounts where client_id=c and user_id=auth.uid() for update;
  if not found then raise insufficient_privilege; end if;
  if p_enabled then
    insert into pt_data.permissions(client_id,purpose,notice) values(c,p_purpose,'2026-12-30')
      on conflict (client_id,purpose) do update set notice=excluded.notice,granted_at=now();
  else
    delete from pt_data.permissions where client_id=c and purpose=p_purpose;
    delete from pt_data.journal where client_id=c and pt_data.purpose(kind)=p_purpose;
  end if;
end $$;
create function public.pt_set_permission(p_purpose text,p_enabled boolean) returns void
language sql security invoker set search_path='' as $$select pt_data.set_permission(p_purpose,p_enabled)$$;
revoke all on function pt_data.set_permission(text,boolean),public.pt_set_permission(text,boolean) from public,anon,authenticated;
grant execute on function pt_data.set_permission(text,boolean),public.pt_set_permission(text,boolean) to authenticated;

-- Workspace imports must never remove accounts implicitly. Require an explicit,
-- revision-checked removal of one card. This trigger is also a final guard for
-- old clients, including those restoring an old backup.
create or replace function pt_data.journal_cleanup() returns trigger
language plpgsql security definer set search_path='' as $$
declare removed text;
begin
  if auth.uid() is null then return new; end if;
  perform pt_data.require_admin();
  for removed in
    select c->>'id' from jsonb_array_elements(old.data->'clients') c
    except select c->>'id' from jsonb_array_elements(new.data->'clients') c
  loop
    if removed is null or removed is distinct from nullif(current_setting('pt.removing_card',true),'') then
      raise exception using errcode='PT409',message='Remove individual clients explicitly before restoring';
    end if;
    delete from pt_data.journal where client_id=removed;
  end loop;
  return new;
end $$;

-- Removes only the selected invited client, never a coach. Accounts, messages,
-- data, workout logs and tokens are removed in ONE transaction. Foreign-key
-- errors (e.g. owned storage files) roll back the entire operation.
create function pt_data.erase_client(p_client text,p_revision bigint) returns bigint
language plpgsql security definer set search_path='' as $$
declare doc jsonb; member uuid; pos int; result bigint;
begin
  perform pt_data.require_admin();
  select data into doc from pt_data.workspace where singleton and revision=p_revision for update;
  if not found or p_client is null or p_client='' then raise sqlstate 'PT409'; end if;
  select (idx-1)::int into strict pos from jsonb_array_elements(doc->'clients') with ordinality as x(c,idx)
    where c->>'id'=p_client;
  select user_id into member from pt_data.client_accounts where client_id=p_client for update;
  if member is not null and exists(select from pt_data.admins where user_id=member) then
    raise insufficient_privilege;
  end if;
  perform set_config('pt.removing_card',p_client,true);
  result:=pt_data.pt_workspace_write(p_revision,jsonb_set(doc,'{clients}',(doc->'clients')-pos));
  perform set_config('pt.removing_card','',true);
  if result is null then raise sqlstate 'PT409'; end if;
  delete from pt_data.client_accounts where client_id=p_client;
  -- A person who linked their pre-existing independent diary keeps that separate account.
  if member is not null and not exists(select from auth.users u where u.id=member and u.raw_app_meta_data->>'sbe_account'='personal') then
    delete from auth.users where id=member and not exists(select 1 from pt_data.admins where user_id=member);
    if not found then raise insufficient_privilege; end if;
  end if;
  return result;
end $$;
create function public.pt_erase_client(p_client text,p_revision bigint) returns bigint
language sql security invoker set search_path='' as $$select pt_data.erase_client(p_client,p_revision)$$;
revoke all on function pt_data.erase_client(text,bigint),public.pt_erase_client(text,bigint) from public,anon,authenticated;
grant execute on function pt_data.erase_client(text,bigint),public.pt_erase_client(text,bigint) to authenticated;
notify pgrst,'reload schema';

-- Personal workouts are not part of the shared workspace. Even coaches cannot see them.
create table pt_data.personal_training(
  owner uuid not null references auth.users(id) on delete cascade,
  id uuid not null, day date not null, exercise text not null check(length(exercise) between 1 and 90),
  result text not null check(length(result) between 1 and 100), saved_at timestamptz not null default now(),
  primary key(owner,id)
);
create index personal_training_order on pt_data.personal_training(owner, day desc, saved_at desc);
alter table pt_data.personal_training enable row level security;
revoke all on pt_data.personal_training from public,anon,authenticated;
create function pt_data.diary(entry jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid();
begin
  if pt_data.session_state() not in ('personal','client') then raise insufficient_privilege; end if;
  if entry is not null then
    if entry->>'delete'='yes' then
      delete from pt_data.personal_training where owner=actor and id=(entry->>'id')::uuid;
    else
      if (entry->>'day')::date not between date '1900-01-01' and (now() at time zone 'Europe/Helsinki')::date+1 then raise invalid_parameter_value; end if;
      perform 1 from auth.users where id=actor for update;
      if (select count(*) from pt_data.personal_training where owner=actor)>=2000 then raise invalid_parameter_value; end if;
      insert into pt_data.personal_training(owner,id,day,exercise,result)
      values(actor,(entry->>'id')::uuid,(entry->>'day')::date,btrim(entry->>'exercise'),btrim(entry->>'result'))
      on conflict do nothing;
    end if;
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id',id,'day',day,'exercise',exercise,'result',result)
    order by day desc,saved_at desc) from pt_data.personal_training where owner=actor),'[]'::jsonb);
end $$;
create function public.pt_diary(entry jsonb) returns jsonb language sql security invoker set search_path=''
as $$ select pt_data.diary(entry) $$;

-- Existing members may accept an invitation delivered directly by their coach.
-- No data is linked by guessing an e-mail, name, or the identifier of a card.
create function pt_data.join_coaching(p_token text) returns void language plpgsql security definer set search_path='' as $$
begin
  if pt_data.session_state()<>'personal' or p_token is null or p_token !~ '^[a-f0-9]{64}$' then raise insufficient_privilege; end if;
  perform 1 from pt_data.workspace where singleton for share;
  update pt_data.client_accounts a set user_id=auth.uid(), invite_hash=null,invite_expires_at=null,linked_at=now()
    where a.invite_hash=encode(sha256(convert_to(p_token,'UTF8')),'hex') and a.invite_expires_at>now() and a.user_id is null
      and exists(select from pt_data.admins where user_id=a.coach_id) and pt_data.client_card(a.client_id) is not null;
  if not found then raise insufficient_privilege; end if;
end $$;
create function public.pt_join_coaching(p_token text) returns void language sql security invoker set search_path=''
as $$select pt_data.join_coaching(p_token)$$;

-- An independent member may close their own account, never someone else's.
create function pt_data.close_personal() returns void language plpgsql security definer set search_path='' as $$
begin
  if pt_data.session_state()<>'personal' or not exists(select from auth.sessions s where s.id=(auth.jwt()->>'session_id')::uuid
    and s.user_id=auth.uid() and s.created_at>now()-interval '5 minutes') then raise insufficient_privilege; end if;
  delete from auth.users u where id=auth.uid() and u.raw_app_meta_data->>'sbe_account'='personal'
    and not exists(select from pt_data.admins where user_id=u.id)
    and not exists(select from pt_data.client_accounts where user_id=u.id);
  if not found then raise insufficient_privilege; end if;
end $$;
create function public.pt_close_personal() returns void language sql security invoker set search_path=''
as $$select pt_data.close_personal()$$;
revoke all on function pt_data.close_personal(),public.pt_close_personal(),pt_data.join_coaching(text),public.pt_join_coaching(text),pt_data.diary(jsonb),public.pt_diary(jsonb) from public,anon,authenticated;
grant execute on function pt_data.close_personal(),public.pt_close_personal(),pt_data.join_coaching(text),public.pt_join_coaching(text),pt_data.diary(jsonb),public.pt_diary(jsonb) to authenticated;

-- Recovery for username-only accounts. Tokens are random, single-use and not
-- shared with the coaches. Only the server can exchange a hashed recovery key.
create table pt_data.recovery_keys (
  member uuid primary key references auth.users(id) on delete cascade, digest text unique not null
);
alter table pt_data.recovery_keys enable row level security;
revoke all on pt_data.recovery_keys from public,anon,authenticated;
grant select,update on pt_data.recovery_keys to service_role;
-- Create the recovery record in the same transaction as Auth. The hash is
-- only a bootstrap value. Rotation never consults possibly stale JWT metadata.
create function pt_data.init_personal_key() returns trigger language plpgsql security definer set search_path='' as $$
begin
  if new.raw_app_meta_data->>'sbe_account'='personal' then
    insert into pt_data.recovery_keys(member,digest) values(new.id,new.raw_app_meta_data->>'sbe_initial_digest');
  end if;
  return new;
end $$;
revoke all on function pt_data.init_personal_key() from public,anon,authenticated;
create trigger pt_personal_key after insert on auth.users for each row execute function pt_data.init_personal_key();
create function public.pt_rotate_key(p_member uuid,p_old text,p_new text) returns boolean language plpgsql
security invoker set search_path='' as $$
begin
  if p_member is null or p_new is null or p_new !~ '^[0-9a-f]{64}$' then raise invalid_parameter_value; end if;
  update pt_data.recovery_keys set digest=p_new where member=p_member and digest=p_old;
  return found;
end $$;
create function pt_data.recover_member(p_digest text) returns uuid language sql stable security definer set search_path=''
as $$
  select u.id from pt_data.recovery_keys k join auth.users u on u.id=k.member
  where k.digest=p_digest and u.raw_app_meta_data->>'sbe_account'='personal'
    and not exists(select from pt_data.admins where user_id=u.id)
$$;
create function public.pt_recover_member(p_digest text) returns uuid language sql stable security invoker set search_path=''
as $$ select pt_data.recover_member(p_digest) $$;
revoke all on function public.pt_rotate_key(uuid,text,text),pt_data.recover_member(text),public.pt_recover_member(text) from public,anon,authenticated;
grant execute on function public.pt_rotate_key(uuid,text,text),pt_data.recover_member(text),public.pt_recover_member(text) to service_role;
notify pgrst,'reload schema';
