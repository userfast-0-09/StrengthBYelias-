begin;

create table if not exists pt_data.client_accounts (
  client_id text primary key,
  coach_id uuid references auth.users (id) on delete set null,
  user_id uuid unique references auth.users (id) on delete set null,
  email text not null,
  linked_at timestamptz,
  invite_hash text unique,
  invite_expires_at timestamptz
);

create table if not exists pt_data.messages (
  id bigint generated always as identity primary key,
  client_id text not null references pt_data.client_accounts (client_id) on delete cascade,
  sender_id uuid references auth.users (id) on delete set null,
  request_id uuid not null,
  unique (sender_id, request_id),
  body text not null check (length(btrim(body)) between 1 and 2000),
  sent_at timestamptz not null default now()
);
create index if not exists messages_client_id_id_idx on pt_data.messages (client_id, id desc);

alter table pt_data.client_accounts enable row level security;
alter table pt_data.messages enable row level security;
revoke all on pt_data.client_accounts, pt_data.messages from public, anon, authenticated;

create or replace function pt_data.client_card(p_client text)
returns jsonb
language sql stable set search_path = ''
as $$
  select c.card
  from pt_data.workspace as w
  cross join lateral jsonb_array_elements(w.data -> 'clients') as c(card)
  where c.card ->> 'id' = p_client
  limit 1
$$;

create or replace function pt_data.client_access(p_client text)
returns pt_data.client_accounts
language plpgsql stable set search_path = ''
as $$
declare
  account pt_data.client_accounts;
begin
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

create or replace function pt_data.pt_invite_client(p_client text, p_email text)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  email_address text := lower(btrim(p_email));
  token text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
begin
  perform pt_data.require_admin();
  if pt_data.client_card(p_client) is null or email_address is null
     or length(email_address) > 254 or email_address !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise sqlstate '22023' using message = 'Invalid client or email';
  end if;
  if exists (select 1 from auth.users as u where lower(u.email) = email_address) then
    raise sqlstate '23505' using message = 'Email already in use';
  end if;

  insert into pt_data.client_accounts as a (client_id, coach_id, email, invite_hash, invite_expires_at)
  values (p_client, auth.uid(), email_address, encode(sha256(convert_to(token, 'UTF8')), 'hex'), now() + interval '48 hours')
  on conflict (client_id) do update set
    email = excluded.email, invite_hash = excluded.invite_hash, invite_expires_at = excluded.invite_expires_at
  where a.linked_at is null and a.coach_id = auth.uid();

  if not found then
    raise sqlstate '42501' using message = 'Client already linked or assigned to another coach';
  end if;
  return token;
end;
$$;

create or replace function pt_data.pt_client_invite_email(p_hash text)
returns text
language sql stable security definer set search_path = ''
as $$
  select a.email from pt_data.client_accounts as a
  join pt_data.admins as coach on coach.user_id = a.coach_id
  where a.invite_hash = p_hash and a.user_id is null and a.invite_expires_at > now()
    and pt_data.client_card(a.client_id) is not null
$$;

create or replace function pt_data.claim_client_invite()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  invitation text := new.raw_app_meta_data ->> 'pt_client_invitation';
begin
  if invitation is null or new.email_confirmed_at is null then return new; end if;
  if tg_op = 'UPDATE' then
    if old.email_confirmed_at is not null
       and (old.raw_app_meta_data ->> 'pt_client_invitation') is not distinct from invitation then
      return new;
    end if;
  end if;

  update pt_data.client_accounts as a
  set user_id = new.id, linked_at = now(), invite_hash = null, invite_expires_at = null
  where a.invite_hash = invitation and a.email = lower(btrim(new.email))
    and a.user_id is null and a.invite_expires_at > now()
    and exists (select 1 from pt_data.admins as coach where coach.user_id = a.coach_id)
    and pt_data.client_card(a.client_id) is not null;
  if not found then
    raise sqlstate '22023' using message = 'Invalid or expired client invitation';
  end if;
  return new;
end;
$$;

drop trigger if exists pt_claim_client_invite on auth.users;
create trigger pt_claim_client_invite
after insert or update of raw_app_meta_data, email_confirmed_at on auth.users
for each row execute function pt_data.claim_client_invite();

create or replace function pt_data.assignment_belongs_to_client(p_client text, p_assignment text)
returns boolean
language sql stable set search_path = ''
as $$
  select count(*) = 1 and coalesce(bool_and(c.card ->> 'id' = p_client), false)
  from pt_data.workspace as w
  cross join lateral jsonb_array_elements(w.data -> 'clients') as c(card)
  cross join lateral jsonb_array_elements(c.card -> 'assignments') as a(assignment)
  where a.assignment ->> 'id' = p_assignment
$$;

create or replace function pt_data.pt_portal_read()
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  account pt_data.client_accounts := pt_data.client_access(null);
  card jsonb := pt_data.client_card(account.client_id);
  active_assignment jsonb := card -> 'assignments' -> -1;
begin
  if not pt_data.assignment_belongs_to_client(account.client_id, active_assignment ->> 'id') then
    active_assignment := null;
  end if;
  return jsonb_build_object(
    'name', card ->> 'name',
    'chat', exists (select 1 from pt_data.admins as coach where coach.user_id = account.coach_id),
    'packet', case when active_assignment is not null then jsonb_build_object(
      'type', 'strenghtbyelias-program', 'version', 1, 'assignment', active_assignment
    ) end,
    'logs', coalesce((
      select jsonb_agg(recent.data order by recent.created_at)
      from (
        with own_assignments as (
          select a.assignment ->> 'id' as id
          from jsonb_array_elements(card -> 'assignments') as a(assignment)
        ), unique_assignments as (
          select own.id
          from pt_data.workspace as w
          cross join lateral jsonb_array_elements(w.data -> 'clients') as c(client)
          cross join lateral jsonb_array_elements(c.client -> 'assignments') as a(assignment)
          join own_assignments as own on own.id = a.assignment ->> 'id'
          group by own.id having count(*) = 1
        )
        select l.data, l.created_at from pt_data.workout_logs as l
        join unique_assignments as a on a.id = l.assignment
        order by l.created_at desc limit 5000
      ) as recent
    ), '[]'::jsonb)
  );
end;
$$;

-- Account and shared-link writes use the same validation, storage and idempotency.
create or replace function pt_data.pt_portal_log(
  p_assignment text, p_id text, p_workout text, p_date date, p_note text, p_actual jsonb
)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  account pt_data.client_accounts := pt_data.client_access(null);
  share_token text;
begin
  -- Keep the selected program stable until its log is saved.
  perform 1 from pt_data.workspace where singleton for share;
  if (pt_data.client_card(account.client_id) -> 'assignments' -> -1 ->> 'id') is distinct from p_assignment
     or not pt_data.assignment_belongs_to_client(account.client_id, p_assignment) then
    raise sqlstate '22023' using message = 'Unknown active assignment';
  end if;

  -- The existing log store uses a link row as its foreign key. Its token stays server-side.
  insert into pt_data.links (assignment, token)
  values (p_assignment, replace(gen_random_uuid()::text, '-', '') || left(replace(gen_random_uuid()::text, '-', ''), 16))
  on conflict (assignment) do nothing;
  select l.token into share_token from pt_data.links as l where l.assignment = p_assignment;
  return pt_data.pt_client_log(share_token, p_id, p_workout, p_date, p_note, p_actual);
end;
$$;

create or replace function pt_data.pt_chat_read(p_client text, p_before bigint, p_after bigint)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  account pt_data.client_accounts := pt_data.client_access(p_client);
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', recent.id::text, 'body', recent.body, 'at', recent.sent_at,
      'mine', coalesce(recent.sender_id = auth.uid(), false)
    ) order by recent.id)
    from (
      select m.id, m.body, m.sent_at, m.sender_id
      from pt_data.messages as m where m.client_id = account.client_id
        and (p_before is null or m.id < p_before)
        and (p_after is null or m.id > p_after)
      order by case when p_after is not null then m.id end asc, m.id desc
      limit 50
    ) as recent
  ), '[]'::jsonb);
end;
$$;

create or replace function pt_data.pt_chat_send(p_client text, p_body text, p_request uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  account pt_data.client_accounts := pt_data.client_access(p_client);
  message text := btrim(p_body);
begin
  if not exists (select 1 from pt_data.admins as coach where coach.user_id = account.coach_id) then
    raise sqlstate '42501' using message = 'Coach unavailable';
  end if;
  if p_request is null or message is null or message !~ '[^[:space:]]' or length(message) not between 1 and 2000 then
    raise sqlstate '22023' using message = 'Invalid message';
  end if;
  -- Serialize inserts per chat so polling can read newly committed IDs in order.
  perform 1 from pt_data.client_accounts where client_id = account.client_id for update;
  insert into pt_data.messages (client_id, sender_id, request_id, body)
  values (account.client_id, auth.uid(), p_request, message)
  on conflict (sender_id, request_id) do nothing;
end;
$$;

revoke all on function pt_data.client_card(text), pt_data.client_access(text), pt_data.assignment_belongs_to_client(text, text), pt_data.claim_client_invite() from public, anon, authenticated;
grant usage on schema pt_data to service_role;

create or replace function public.pt_invite_client(p_client text, p_email text)
returns text
language sql security invoker set search_path = ''
as $$ select pt_data.pt_invite_client(p_client, p_email) $$;
revoke all on function pt_data.pt_invite_client(text, text), public.pt_invite_client(text, text) from public, anon, authenticated, service_role;
grant execute on function pt_data.pt_invite_client(text, text), public.pt_invite_client(text, text) to authenticated;

create or replace function public.pt_client_invite_email(p_hash text)
returns text
language sql stable security invoker set search_path = ''
as $$ select pt_data.pt_client_invite_email(p_hash) $$;
revoke all on function pt_data.pt_client_invite_email(text), public.pt_client_invite_email(text) from public, anon, authenticated, service_role;
grant execute on function pt_data.pt_client_invite_email(text), public.pt_client_invite_email(text) to service_role;

create or replace function public.pt_portal_read()
returns jsonb
language sql stable security invoker set search_path = ''
as $$ select pt_data.pt_portal_read() $$;
revoke all on function pt_data.pt_portal_read(), public.pt_portal_read() from public, anon, authenticated, service_role;
grant execute on function pt_data.pt_portal_read(), public.pt_portal_read() to authenticated;

create or replace function public.pt_portal_log(p_assignment text, p_id text, p_workout text, p_date date, p_note text, p_actual jsonb)
returns jsonb
language sql security invoker set search_path = ''
as $$ select pt_data.pt_portal_log(p_assignment, p_id, p_workout, p_date, p_note, p_actual) $$;
revoke all on function pt_data.pt_portal_log(text, text, text, date, text, jsonb), public.pt_portal_log(text, text, text, date, text, jsonb) from public, anon, authenticated, service_role;
grant execute on function pt_data.pt_portal_log(text, text, text, date, text, jsonb), public.pt_portal_log(text, text, text, date, text, jsonb) to authenticated;

create or replace function public.pt_chat_read(p_client text, p_before bigint, p_after bigint)
returns jsonb
language sql stable security invoker set search_path = ''
as $$ select pt_data.pt_chat_read(p_client, p_before, p_after) $$;
revoke all on function pt_data.pt_chat_read(text, bigint, bigint), public.pt_chat_read(text, bigint, bigint) from public, anon, authenticated, service_role;
grant execute on function pt_data.pt_chat_read(text, bigint, bigint), public.pt_chat_read(text, bigint, bigint) to authenticated;

create or replace function public.pt_chat_send(p_client text, p_body text, p_request uuid)
returns void
language sql security invoker set search_path = ''
as $$ select pt_data.pt_chat_send(p_client, p_body, p_request) $$;
revoke all on function pt_data.pt_chat_send(text, text, uuid), public.pt_chat_send(text, text, uuid) from public, anon, authenticated, service_role;
grant execute on function pt_data.pt_chat_send(text, text, uuid), public.pt_chat_send(text, text, uuid) to authenticated;

notify pgrst, 'reload schema';

commit;
