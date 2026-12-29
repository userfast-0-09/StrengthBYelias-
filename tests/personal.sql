-- Only for the in-memory Auth fixture in tests/database.cjs.
begin;
do $$
declare
  a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); row_id uuid:=gen_random_uuid();
  coach uuid:=(select user_id from pt_data.admins limit 1);
  card text:=gen_random_uuid()::text; token text; snap jsonb; doc jsonb;
begin
  insert into auth.users(id,email) values(a,'runner01@members.strenghtbyelias.invalid');
  update auth.users set email_confirmed_at=now(),raw_app_meta_data=jsonb_build_object('sbe_account','personal','sbe_initial_digest',repeat('a',64)) where id=a;
  insert into auth.users(id,email,email_confirmed_at,raw_app_meta_data) values
    (b,'runner02@members.strenghtbyelias.invalid',now(),jsonb_build_object('sbe_account','personal','sbe_initial_digest',repeat('d',64)));
  set constraints all immediate;
  insert into auth.sessions(id,user_id) values(a,a),(b,b);
  if has_function_privilege('authenticated','public.pt_rotate_key(uuid,text,text)','execute')
      or has_function_privilege('authenticated','public.pt_recover_member(text)','execute')
      or has_function_privilege('anon','public.pt_diary(jsonb)','execute')
      or has_table_privilege('authenticated','pt_data.personal_training','select') then
    raise exception 'private access rights';
  end if;
  set local role service_role;
  for i in 1..13 loop
    if public.pt_register_gate(repeat('7',64)) is distinct from (i<=12) then raise exception 'signup rate';end if;
  end loop;
  if public.pt_rotate_key(a,null,repeat('a',64)) then raise exception 'key overwrite';end if;
  if public.pt_recover_member(repeat('a',64)) is distinct from a then raise exception 'lookup';end if;
  if not public.pt_rotate_key(a,repeat('a',64),repeat('b',64)) then raise exception 'rotate';end if;
  if public.pt_rotate_key(a,repeat('a',64),repeat('c',64)) or public.pt_recover_member(repeat('a',64)) is not null then raise exception 'replay';end if;
  if public.pt_recover_member(repeat('b',64)) is distinct from a then raise exception 'new key';end if;
  reset role;
  perform set_config('request.jwt.claim.sub',a::text,true);
  set local role authenticated;
  if public.pt_session_state()<>'personal' then raise exception 'registration';end if;
  perform public.pt_diary(jsonb_build_object('id',row_id,'day',current_date,'exercise','Test','result','3x6'));
  begin perform public.pt_workspace_read();raise exception 'unexpected access';exception when insufficient_privilege then null;end;
  perform set_config('request.jwt.claim.sub',b::text,true);
  if public.pt_diary(jsonb_build_object('id',row_id,'delete','yes'))<>'[]'::jsonb then raise exception 'private diary';end if;
  perform public.pt_close_personal();
  perform set_config('request.jwt.claim.sub',coach::text,true);
  snap:=public.pt_workspace_read();
  doc:=jsonb_set(snap->'data','{clients}',jsonb_build_array(jsonb_build_object('id',card,'assignments','[]'::jsonb)));
  perform public.pt_workspace_write((snap->>'revision')::bigint,doc);
  token:=public.pt_invite_client(card,'member@example.invalid');
  perform set_config('request.jwt.claim.sub',a::text,true);
  perform public.pt_join_coaching(token);
  if public.pt_session_state()<>'client' or jsonb_array_length(public.pt_diary(null))<>1 then raise exception 'join'; end if;
  begin perform public.pt_join_coaching(token); raise exception 'reuse';exception when insufficient_privilege then null;end;
  perform set_config('request.jwt.claim.sub',coach::text,true);
  perform public.pt_erase_client(card,(public.pt_workspace_read()->>'revision')::bigint);
  perform set_config('request.jwt.claim.sub',a::text,true);
  if public.pt_session_state()<>'personal' or jsonb_array_length(public.pt_diary(null))<>1 then raise exception 'private data';end if;
  perform public.pt_close_personal();
  reset role;
  if exists(select from auth.users where id in (a,b)) or exists(select from pt_data.recovery_keys) or exists(select from pt_data.personal_training) then raise exception 'private deletion';end if;
end $$;
select 'registration, isolation, linking and explicit deletion passed' as ok;
rollback;
