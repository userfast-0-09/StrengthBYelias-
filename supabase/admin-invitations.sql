create table pt_data.admin_invites (
  token_hash text primary key check (token_hash ~ '^[0-9a-f]{64}$'),
  email text not null unique check (email = lower(trim(email))),
  expires_at timestamptz not null,
  claimed_at timestamptz,
  user_id uuid references auth.users (id) on delete set null
);
alter table pt_data.admin_invites enable row level security;
revoke all on table pt_data.admin_invites from public, anon, authenticated;
grant usage on schema pt_data to service_role;
grant select on table pt_data.admin_invites to service_role;

create function public.pt_admin_invite_email(p_hash text)
returns text
language sql stable security invoker
set search_path = ''
as $$
  select i.email from pt_data.admin_invites as i
  where i.token_hash = p_hash and i.claimed_at is null and i.expires_at > now()
$$;
revoke all on function public.pt_admin_invite_email(text) from public, anon, authenticated;
grant execute on function public.pt_admin_invite_email(text) to service_role;

create function pt_data.claim_admin_invite()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  invitation text := new.raw_app_meta_data ->> 'pt_admin_invitation';
begin
  if invitation is null or new.email_confirmed_at is null then
    return new;
  end if;
  if tg_op = 'UPDATE' then
    if old.email_confirmed_at is not null
       and (old.raw_app_meta_data ->> 'pt_admin_invitation') is not distinct from invitation then
      return new;
    end if;
  end if;

  update pt_data.admin_invites
  set claimed_at = now(), user_id = new.id
  where token_hash = invitation and email = lower(trim(new.email))
    and claimed_at is null and expires_at > now();
  if not found then
    raise sqlstate '22023' using message = 'Invalid or expired setup link';
  end if;

  insert into pt_data.admins (user_id) values (new.id);
  return new;
end;
$$;
revoke all on function pt_data.claim_admin_invite() from public, anon, authenticated;
create trigger pt_claim_admin_invite
after insert or update of raw_app_meta_data, email_confirmed_at on auth.users
for each row execute function pt_data.claim_admin_invite();
