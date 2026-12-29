-- Only the server can resolve an alias. Provision the accounts separately.
create table public.pt_coach_aliases (
  handle text primary key check (handle ~ '^[a-z][a-z0-9_-]{2,30}$'),
  coach_id uuid not null unique references pt_data.admins(user_id) on delete cascade
);
alter table public.pt_coach_aliases enable row level security;
revoke all on public.pt_coach_aliases from public, anon, authenticated, service_role;
grant select on public.pt_coach_aliases to service_role;

-- A short-lived, pseudonymous bucket per network, independent of signup limits.
create table pt_data.signin_limits (
  bucket text primary key,
  window_at timestamptz not null,
  attempts int not null
);
alter table pt_data.signin_limits enable row level security;
revoke all on pt_data.signin_limits from public, anon, authenticated;
grant select,insert,update,delete on pt_data.signin_limits to service_role;
grant usage on schema pt_data to service_role;

create function public.pt_signin_gate(p_bucket text) returns boolean
language plpgsql security invoker set search_path = '' as $$
declare n integer;
begin
  if p_bucket is null or p_bucket !~ '^[0-9a-f]{64}$' then return false; end if;
  delete from pt_data.signin_limits where window_at < now() - interval '10 minutes';
  insert into pt_data.signin_limits as s (bucket,window_at,attempts) values(p_bucket,now(),1)
    on conflict (bucket) do update set attempts=s.attempts+1 returning attempts into n;
  return n <= 15;
end $$;
revoke all on function public.pt_signin_gate(text) from public, anon, authenticated;
grant execute on function public.pt_signin_gate(text) to service_role;
