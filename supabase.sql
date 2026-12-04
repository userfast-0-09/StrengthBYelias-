begin;

create schema if not exists pt_data;
revoke all on schema pt_data from public, anon, authenticated;

create table if not exists pt_data.admins (
  user_id uuid primary key references auth.users (id) on delete cascade
);

create table if not exists pt_data.workspace (
  singleton boolean primary key default true check (singleton),
  revision bigint not null default 0,
  data jsonb not null default '{"version":1,"clients":[],"programs":[]}'::jsonb
);
insert into pt_data.workspace (singleton) values (true) on conflict do nothing;

create table if not exists pt_data.links (
  assignment text primary key,
  token text not null unique check (token ~ '^[a-f0-9]{48}$')
);

create table if not exists pt_data.workout_logs (
  assignment text not null references pt_data.links (assignment) on delete cascade,
  id text not null,
  created_at timestamptz not null default now(),
  data jsonb not null,
  primary key (assignment, id)
);

alter table pt_data.admins enable row level security;
alter table pt_data.workspace enable row level security;
alter table pt_data.links enable row level security;
alter table pt_data.workout_logs enable row level security;
revoke all on all tables in schema pt_data from public, anon, authenticated;

create or replace function pt_data.require_admin()
returns void
language plpgsql
stable
set search_path = ''
as $$
begin
  if not exists (select 1 from pt_data.admins as a where a.user_id = auth.uid()) then
    raise sqlstate '42501' using message = 'Admin access required';
  end if;
end;
$$;

create or replace function pt_data.active_assignment(p_assignment text)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select c.client -> 'assignments' -> -1
  from pt_data.workspace as w
  cross join lateral jsonb_array_elements(w.data -> 'clients') as c(client)
  where (c.client -> 'assignments' -> -1 ->> 'id') = p_assignment
  limit 1
$$;

create or replace function pt_data.pt_workspace_read()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  result jsonb;
begin
  perform pt_data.require_admin();
  select jsonb_build_object(
    'data', w.data, 'revision', w.revision,
    'logs', coalesce((
      select jsonb_agg(recent.data order by recent.created_at)
      from (
        select l.data, l.created_at from pt_data.workout_logs as l
        order by l.created_at desc limit 5000
      ) as recent
    ), '[]'::jsonb)
  ) into result from pt_data.workspace as w where w.singleton;
  return result;
end;
$$;

create or replace function pt_data.pt_workspace_write(p_revision bigint, p_data jsonb)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  next_revision bigint;
begin
  perform pt_data.require_admin();
  if (p_data ->> 'version') is distinct from '1'
    or jsonb_typeof(p_data -> 'clients') is distinct from 'array'
    or jsonb_typeof(p_data -> 'programs') is distinct from 'array'
    or octet_length(p_data::text) > 4000000 then
    raise sqlstate '22023' using message = 'Invalid workspace data';
  end if;

  update pt_data.workspace
  set data = p_data, revision = revision + 1
  where singleton and revision = p_revision
  returning revision into next_revision;
  if next_revision is not null then
    delete from pt_data.links as l
    where not exists (
      select 1
      from jsonb_array_elements(p_data -> 'clients') as c(client)
      cross join lateral jsonb_array_elements(c.client -> 'assignments') as a(assignment)
      where a.assignment ->> 'id' = l.assignment
    );
  end if;
  return next_revision;
end;
$$;

create or replace function pt_data.pt_issue_link(p_assignment text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  share_token text;
begin
  perform pt_data.require_admin();
  if pt_data.active_assignment(p_assignment) is null then
    raise sqlstate '22023' using message = 'Unknown active assignment';
  end if;
  insert into pt_data.links (assignment, token)
  values (
    p_assignment,
    replace(gen_random_uuid()::text, '-', '') ||
      left(replace(gen_random_uuid()::text, '-', ''), 16)
  )
  on conflict (assignment) do nothing;
  select l.token into share_token from pt_data.links as l where l.assignment = p_assignment;
  return share_token;
end;
$$;

create or replace function pt_data.link_assignment(p_token text)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  assignment_data jsonb;
begin
  if p_token ~ '^[a-f0-9]{48}$' then
    select pt_data.active_assignment(l.assignment)
      into assignment_data from pt_data.links as l where l.token = p_token;
  end if;
  if assignment_data is null then
    raise sqlstate '22023' using message = 'Invalid or expired link';
  end if;
  return assignment_data;
end;
$$;

create or replace function pt_data.pt_client_read(p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  assignment_data jsonb := pt_data.link_assignment(p_token);
begin
  return jsonb_build_object(
    'packet', jsonb_build_object(
      'type', 'strenghtbyelias-program', 'version', 1, 'assignment', assignment_data
    ),
    'logs', coalesce((
      select jsonb_agg(l.data order by l.created_at)
      from pt_data.workout_logs as l where l.assignment = assignment_data ->> 'id'
    ), '[]'::jsonb)
  );
end;
$$;

create or replace function pt_data.pt_client_log(
  p_token text, p_id text, p_workout text, p_date date, p_note text, p_actual jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  assignment_data jsonb := pt_data.link_assignment(p_token);
  assignment_id text := assignment_data ->> 'id';
  workout_data jsonb;
  entry jsonb;
begin
  if p_id is null or p_id !~ '^[a-z0-9-]{8,70}$' or p_date is null
     or p_date not between date '1900-01-01' and current_date + 1
     or p_note is null or length(p_note) > 450
     or jsonb_typeof(p_actual) is distinct from 'array' then
    raise sqlstate '22023' using message = 'Invalid workout log';
  end if;

  select w.workout into workout_data
  from jsonb_array_elements(assignment_data -> 'program' -> 'workouts') as w(workout)
  where w.workout ->> 'id' = p_workout limit 1;

  if workout_data is null or jsonb_array_length(p_actual) <> jsonb_array_length(workout_data -> 'exercises')
     or exists (
       select 1 from jsonb_array_elements(p_actual) as a(value)
       where jsonb_typeof(a.value) <> 'string' or length(a.value #>> '{}') > 45
     ) then
    raise sqlstate '22023' using message = 'Invalid exercise entries';
  end if;

  -- Serialize writes per link. The cap applies even if two requests arrive together.
  perform 1 from pt_data.links where assignment = assignment_id for update;
  select l.data into entry from pt_data.workout_logs as l
  where l.assignment = assignment_id and l.id = p_id;
  if entry is not null then return entry; end if;
  if (select count(*) from pt_data.workout_logs where assignment = assignment_id) >= 5000 then
    raise sqlstate '22023' using message = 'Workout log limit reached';
  end if;

  select jsonb_build_object(
    'id', p_id, 'assignmentId', assignment_id, 'date', p_date, 'title', workout_data ->> 'name',
    'note', p_note, 'readings', jsonb_agg(jsonb_build_object(
      'name', e.exercise ->> 'name',
      'target', (e.exercise ->> 'sets') || ' × ' || (e.exercise ->> 'reps'),
      'actual', p_actual ->> ((e.position - 1)::integer)
    ) order by e.position)
  ) into entry
  from jsonb_array_elements(workout_data -> 'exercises') with ordinality as e(exercise, position);

  insert into pt_data.workout_logs (assignment, id, data) values (assignment_id, p_id, entry);
  return entry;
end;
$$;

create or replace function public.pt_workspace_read()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select pt_data.pt_workspace_read()
$$;

create or replace function public.pt_workspace_write(p_revision bigint, p_data jsonb)
returns bigint
language sql
security invoker
set search_path = ''
as $$
  select pt_data.pt_workspace_write(p_revision, p_data)
$$;

create or replace function public.pt_issue_link(p_assignment text)
returns text
language sql
security invoker
set search_path = ''
as $$
  select pt_data.pt_issue_link(p_assignment)
$$;

create or replace function public.pt_client_read(p_token text)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select pt_data.pt_client_read(p_token)
$$;

create or replace function public.pt_client_log(p_token text, p_id text, p_workout text, p_date date, p_note text, p_actual jsonb)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
  select pt_data.pt_client_log(p_token, p_id, p_workout, p_date, p_note, p_actual)
$$;

-- Only the public wrappers are exposed by the Data API.

revoke all on all functions in schema pt_data from public, anon, authenticated;
revoke all on function public.pt_workspace_read() from public, anon, authenticated;
revoke all on function public.pt_workspace_write(bigint, jsonb) from public, anon, authenticated;
revoke all on function public.pt_issue_link(text) from public, anon, authenticated;
revoke all on function public.pt_client_read(text) from public, anon, authenticated;
revoke all on function public.pt_client_log(text, text, text, date, text, jsonb) from public, anon, authenticated;

grant usage on schema pt_data to anon, authenticated;
grant execute on function pt_data.pt_workspace_read() to authenticated;
grant execute on function public.pt_workspace_read() to authenticated;
grant execute on function pt_data.pt_workspace_write(p_revision bigint, p_data jsonb) to authenticated;
grant execute on function public.pt_workspace_write(p_revision bigint, p_data jsonb) to authenticated;
grant execute on function pt_data.pt_issue_link(p_assignment text) to authenticated;
grant execute on function public.pt_issue_link(p_assignment text) to authenticated;
grant execute on function pt_data.pt_client_read(p_token text) to anon, authenticated;
grant execute on function public.pt_client_read(p_token text) to anon, authenticated;
grant execute on function pt_data.pt_client_log(p_token text, p_id text, p_workout text, p_date date, p_note text, p_actual jsonb) to anon, authenticated;
grant execute on function public.pt_client_log(p_token text, p_id text, p_workout text, p_date date, p_note text, p_actual jsonb) to anon, authenticated;

commit;
