-- Run after client-portal.sql. Existing programs, users, messages and logs stay intact.
begin;
create table if not exists pt_data.journal (
  id uuid primary key default gen_random_uuid(),
  client_id text not null,
  author uuid references auth.users(id) on delete set null,
  kind text not null check (kind in ('plan','event','fee','note','feedback','check','measure','meal','day','intake')),
  day date not null check(day between '1900-01-01' and '2200-12-31'),
  fields jsonb not null check(jsonb_typeof(fields)='object' and octet_length(fields::text)<=12000),
  version int not null default 1,
  updated_at timestamptz not null default now()
);
create index if not exists journal_client on pt_data.journal(client_id,day desc);
create index if not exists journal_author on pt_data.journal(author);
alter table pt_data.journal enable row level security;
revoke all on pt_data.journal from public, anon, authenticated;

-- Private helpers are reached only through the authenticated functions below.
create or replace function pt_data.journal_read(p_after uuid)
returns jsonb language plpgsql stable security definer set search_path=''
as $$
declare
  actor uuid := auth.uid();
  coach boolean := exists(select 1 from pt_data.admins where user_id=actor);
  own_id text;
begin
  if actor is null then raise insufficient_privilege; end if;
  if not coach then own_id := (pt_data.client_access(null)).client_id; end if;
  return jsonb_build_object(
    'client',own_id,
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
  if actor is null then raise insufficient_privilege; end if;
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

create or replace function pt_data.journal_cleanup()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
  if auth.uid() is null then return new; end if;
  perform pt_data.require_admin();
  delete from pt_data.journal j where j.client_id in (
    select c->>'id' from jsonb_array_elements(old.data->'clients') c
    except select c->>'id' from jsonb_array_elements(new.data->'clients') c
  );
  return new;
end;
$$;
revoke all on function pt_data.journal_cleanup() from public, anon, authenticated;
drop trigger if exists pt_cleanup_journal on pt_data.workspace;
create trigger pt_cleanup_journal after update of data on pt_data.workspace
for each row execute function pt_data.journal_cleanup();

create or replace function public.pt_journal_read(p_after uuid)
returns jsonb language sql stable security invoker set search_path=''
as $$ select pt_data.journal_read(p_after) $$;
create or replace function public.pt_journal_write(p_batch jsonb)
returns void language sql security invoker set search_path=''
as $$ select pt_data.journal_write(p_batch) $$;
revoke all on function pt_data.journal_read(uuid),public.pt_journal_read(uuid),
  pt_data.journal_write(jsonb),public.pt_journal_write(jsonb) from public, anon, authenticated;
grant execute on function pt_data.journal_read(uuid),public.pt_journal_read(uuid),
  pt_data.journal_write(jsonb),public.pt_journal_write(jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
