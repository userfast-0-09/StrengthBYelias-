// Offline integration tests. No production credentials or network. Install
// @electric-sql/pglite in a separate test directory and set NODE_PATH to its node_modules.
const fs=require('node:fs');
const {PGlite}=require('@electric-sql/pglite');
const read=name=>fs.readFileSync(name,'utf-8');
const db=new PGlite();
async function run(){
 await db.exec(`create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
 create schema auth;
 create table auth.users(id uuid primary key default gen_random_uuid(),email text unique, email_confirmed_at timestamptz,raw_app_meta_data jsonb default '{}',encrypted_password text);
 create table auth.sessions(id uuid primary key,user_id uuid references auth.users on delete cascade, not_after timestamptz, created_at timestamptz default now());
 create table auth.mfa_factors(user_id uuid references auth.users on delete cascade, status text, factor_type text);
 create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
 create function auth.jwt() returns jsonb language sql stable as $$select jsonb_build_object('session_id',auth.uid(),'aal',coalesce(nullif(current_setting('request.jwt.claim.aal',true),''),'aal2'))$$;
 grant usage on schema auth to anon,authenticated,service_role;
 grant execute on function auth.uid(),auth.jwt() to anon,authenticated,service_role;`);
 for(const f of ['supabase.sql','supabase/admin-invitations.sql','supabase/client-portal.sql','supabase/coaching.sql','supabase/migrations/20261229130936_coach_aliases.sql'])await db.exec(read(f));
 await db.exec(`with people as (insert into auth.users(email,email_confirmed_at) values ('a@example.invalid',now()),('b@example.invalid',now()) returning id) insert into pt_data.admins select id from people;
 insert into auth.sessions select user_id,user_id from pt_data.admins;`);
 for(const migration of fs.readdirSync('supabase/migrations').filter(f=>f.endsWith('.sql')&&!f.endsWith('_coach_aliases.sql')).sort())
 await db.exec('begin;'+read('supabase/migrations/'+migration)+'commit;');
 await db.exec(`do $$
 declare coach uuid:=(select user_id from pt_data.admins limit 1);
 begin
   perform set_config('request.jwt.claim.sub',coach::text,true);
   if public.pt_session_state()<>'enroll' then raise exception 'missing TOTP enrollment';end if;
   begin
     insert into auth.users(email,email_confirmed_at) values ('bad@example.invalid',now());
     set constraints all immediate;
     raise exception 'signup accepted';
   exception when insufficient_privilege then null;end;
   insert into auth.mfa_factors select user_id,'verified','totp' from pt_data.admins;
   perform set_config('request.jwt.claim.aal','aal1',true);
   if public.pt_session_state()<>'verify' then raise exception 'missing challenge';end if;
   begin perform public.pt_workspace_read();raise exception 'missing MFA';exception when insufficient_privilege then null;end;
   begin perform public.pt_journal_read(null);raise exception 'journal missing MFA';exception when insufficient_privilege then null;end;
   perform set_config('request.jwt.claim.aal','aal2',true);
   if public.pt_session_state()<>'renew' then raise exception 'missing renewal';end if;
   update auth.users set encrypted_password='test-only';
   if public.pt_session_state()<>'coach' then raise exception 'coach locked';end if;
 end $$;`);
 for(const f of ['tests/access.sql','tests/coaching-flow.sql','tests/personal.sql'])console.log(f,(await db.exec(read(f))).flatMap(a=>a.rows));
}
run().catch(e=>{console.error(e.message.slice(0,350),e.where,e.detail);process.exitCode=1}).finally(()=>db.close());
