-- Offline only. Exercise both roles and temporary accounts inside one rolled-back transaction.
begin;
do $$
declare
  coach uuid := (select user_id from pt_data.admins order by user_id limit 1);
  other uuid := (select user_id from pt_data.admins order by user_id desc limit 1);
  member uuid := gen_random_uuid();
  card text := gen_random_uuid()::text;
  asn text := gen_random_uuid()::text;
  workout text := gen_random_uuid()::text;
  addr text := member::text||'@example.invalid';
  msg uuid := gen_random_uuid();
  inv text; ih text; old_link text; j jsonb; snap jsonb; packet jsonb;
  course jsonb := jsonb_build_object('id',gen_random_uuid(),'title','Test','note','',
    'workouts',jsonb_build_array(jsonb_build_object('id',workout,'name','Test day',
      'exercises',jsonb_build_array(jsonb_build_object('id',gen_random_uuid(),'name','Test lift','sets','3','reps','8','note','','video','')))));
begin
  if coach is null or other=coach then raise exception 'expected both coaches'; end if;
  if has_table_privilege('authenticated','public.pt_coach_aliases','select') or
     has_table_privilege('anon','public.pt_coach_aliases','select') or
     has_function_privilege('authenticated','public.pt_signin_gate(text)','execute')
  then raise exception 'alias exposure';end if;
  perform set_config('request.jwt.claim.sub',coach::text,true);
  set local role authenticated;
  snap:=public.pt_workspace_read();
  j:=jsonb_set(snap->'data','{clients}',(snap->'data'->'clients')||jsonb_build_array(
    jsonb_build_object('name','QA','goal','','date',current_date,'id',card,'logs','[]'::jsonb,
    'assignments',jsonb_build_array(jsonb_build_object('id',asn,'date',current_date,'program',course)))));
  if public.pt_workspace_write((snap->>'revision')::bigint,j) is null then raise exception 'workspace collision';end if;
  if public.pt_workspace_write((snap->>'revision')::bigint,j) is not null then raise exception 'stale edit';end if;
  inv:=public.pt_invite_client(card,addr);
  if has_function_privilege('authenticated','public.pt_issue_link(text)','execute')
     or has_function_privilege('anon','public.pt_client_read(text)','execute')
     or has_function_privilege('authenticated','pt_data.pt_client_log(text,text,text,date,text,jsonb)','execute')
     then raise exception 'public link access'; end if;
  reset role;
  if not exists(select from pt_data.client_accounts where client_id=card and invite_expires_at=now()+interval '48 hours') then raise exception 'expiry'; end if;
  ih:=encode(sha256(convert_to(inv,'UTF8')),'hex');
  set local role service_role;
  if public.pt_client_invite_email(ih) is distinct from addr then raise exception 'invite lookup';end if;
  reset role;
  insert into auth.users(id,email,email_confirmed_at,raw_app_meta_data) values(member,addr,now(),jsonb_build_object('pt_client_invitation',ih));
  set constraints all immediate;
  set local role service_role;
  if public.pt_client_invite_email(ih) is not null then raise exception 'invite reusable';end if;
  reset role;
  insert into auth.sessions(id,user_id) values(member,member);
  perform set_config('request.jwt.claim.sub',member::text,true);
  set local role authenticated;
  perform public.pt_set_permission('nutrition',true);
  begin perform public.pt_erase_client(card,0); raise exception 'client deletion';exception when insufficient_privilege then null;end;
  perform set_config('request.jwt.claim.sub',coach::text,true);
  perform public.pt_journal_write(jsonb_build_array(jsonb_build_object('client',card,'id',gen_random_uuid(),'kind','plan','date',current_date,'v',0,'p',jsonb_build_object('breakfast','test meal','lunch','lunch','snack','snack','dinner','dinner','supper','supper'))));
  perform set_config('request.jwt.claim.sub',member::text,true);
  set local role authenticated;
  begin
    perform public.pt_workspace_read();raise exception 'member got coach workspace';
  exception when insufficient_privilege then null;end;
  packet:=public.pt_portal_read();
  if packet->'packet'->'assignment'->>'id' is distinct from asn or not (packet->>'chat')::boolean then raise exception 'wrong program';end if;
  if public.pt_journal_read(null)->'items'->0->'p'->>'breakfast' is distinct from 'test meal' then raise exception 'nutrition';end if;
  perform public.pt_chat_send(null,'test',msg);
  perform public.pt_chat_send(null,'test',msg);
  perform public.pt_portal_log(asn,msg::text,workout,current_date,'test','["10x8"]');
  perform public.pt_portal_log(asn,msg::text,workout,current_date,'test','["10x8"]');
  if jsonb_array_length(public.pt_portal_read()->'logs')<>1 then raise exception 'duplicate workout'; end if;
  perform set_config('request.jwt.claim.sub',other::text,true);
  begin
    perform public.pt_chat_read(card,null,null);raise exception 'other coach could read chat';
  exception when insufficient_privilege then null;end;
  perform set_config('request.jwt.claim.sub',coach::text,true);
  if jsonb_array_length(public.pt_chat_read(card,null,null))<>1 then raise exception 'duplicate message';end if;
  perform public.pt_chat_send(card,'reply',gen_random_uuid());
  perform set_config('request.jwt.claim.sub',member::text,true);
  if jsonb_array_length(public.pt_chat_read(null,null,null))<>2 then raise exception 'reply missing';end if;
  perform set_config('request.jwt.claim.sub',coach::text,true);
  snap:=public.pt_workspace_read();
  begin
    perform public.pt_workspace_write((snap->>'revision')::bigint,jsonb_set(j,'{clients}',(j->'clients')-(-1)));
    raise exception 'implicit removal';
  exception when sqlstate 'PT409' then null;end;
  perform public.pt_erase_client(card,(snap->>'revision')::bigint);
  perform set_config('request.jwt.claim.sub',member::text,true);
  begin
    perform public.pt_portal_read(); raise exception 'removed member access';
  exception when insufficient_privilege then null;end;
  reset role;
  if exists(select from auth.users where id=member) or exists(select from pt_data.messages where client_id=card)
    or exists(select from pt_data.client_accounts where client_id=card) or exists(select from pt_data.workout_logs where assignment=asn)
    or exists(select from pt_data.journal where client_id=card) or exists(select from pt_data.permissions where client_id=card)
    or (select count(*) from pt_data.admins)<>2 then raise exception 'failed clean delete';end if;
end;
$$;
select 'coach-client checks passed' as ok;
rollback;
