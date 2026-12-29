-- Offline test fixture for tests/database.cjs only. All changes, including test users, are rolled back.
begin;
do $$
declare
  aid uuid:=(select user_id from pt_data.admins limit 1);
  uid1 uuid:=gen_random_uuid(); uid2 uuid:=gen_random_uuid(); item jsonb; view_data jsonb;
  card1 text:=gen_random_uuid()::text; card2 text:=gen_random_uuid()::text;
begin
  if aid is null then raise exception 'expected coach'; end if;
  if has_function_privilege('anon','public.pt_journal_read(uuid)','execute')
    or has_function_privilege('anon','public.pt_journal_write(jsonb)','execute')
    or has_table_privilege('authenticated','pt_data.journal','select') then raise exception 'unexpected grant'; end if;
  alter table auth.users disable trigger pt_invitation_required;
  insert into auth.users(id,email) values(uid1,uid1::text||'@example.invalid'),(uid2,uid2::text||'@example.invalid');
  alter table auth.users enable trigger pt_invitation_required;
  insert into auth.sessions(id,user_id) values(uid1,uid1),(uid2,uid2);
  perform set_config('request.jwt.claim.sub',aid::text,true);
  update pt_data.workspace set data=jsonb_set(data,'{clients}',(data->'clients') ||
    jsonb_build_array(jsonb_build_object('id',card1),jsonb_build_object('id',card2))) where singleton;
  insert into pt_data.client_accounts(client_id,coach_id,user_id,email) values
    (card1,aid,uid1,uid1::text||'@example.invalid'),(card2,aid,uid2,uid2::text||'@example.invalid');
  set local role authenticated;
  perform set_config('request.jwt.claim.sub',uid1::text,true);
  perform public.pt_set_permission('nutrition',true);
  perform set_config('request.jwt.claim.sub',aid::text,true);
  perform public.pt_journal_write((select jsonb_agg(jsonb_build_object('client',card1,'id',gen_random_uuid(),'kind',kind,'date',current_date,'v',0,'p',jsonb_build_object('text','test')))
   from unnest(array['fee','note','event','plan','feedback']) kind));
  if jsonb_array_length(public.pt_journal_read(null)->'team')<1 then raise exception 'no coach access'; end if;
  perform set_config('request.jwt.claim.sub',uid1::text,true);
  view_data:=public.pt_journal_read(null);
  if jsonb_array_length(view_data->'items')<>3 or view_data->>'team' is not null or view_data->>'links' is not null
    or exists(select 1 from jsonb_array_elements(view_data->'items') rec where rec->>'kind' in ('note','fee')) then raise exception 'private fields'; end if;
  item:=jsonb_build_object('client',card1,'id',gen_random_uuid(),'kind','check','date',current_date,'v',0,'p',jsonb_build_object('text','client test'));
  begin perform public.pt_journal_write(jsonb_build_array(item));raise exception 'consent missing';exception when insufficient_privilege then null;end;
  perform public.pt_set_permission('check',true);
  perform public.pt_journal_write(jsonb_build_array(item));
  begin
    perform public.pt_journal_write(jsonb_build_array(item||jsonb_build_object('kind','note','id',gen_random_uuid())));
    raise exception 'client wrote private record';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claim.sub',uid2::text,true);
  if jsonb_array_length(public.pt_journal_read(null)->'items')<>0 then raise exception 'other client read'; end if;
  begin
    perform public.pt_journal_write(jsonb_build_array(item||'{"v":1}'));
    raise exception 'other client update';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claim.sub',uid1::text,true);
  perform public.pt_journal_write(jsonb_build_array(item||'{"v":1}'));
  begin
    perform public.pt_journal_write(jsonb_build_array(item||'{"v":1}'));
    raise exception 'stale edit';
  exception when sqlstate 'PT409' then null; end;
  perform public.pt_journal_write(jsonb_build_array(item||'{"v":2,"remove":true}'));
  perform public.pt_set_permission('nutrition',false);
  if jsonb_array_length(public.pt_journal_read(null)->'items')<>2 then raise exception 'withdrawal';end if;
  reset role;
  if exists(select from pt_data.journal where kind='plan' and client_id=card1) then raise exception 'retained withdrawn'; end if;
end;
$$;
select 'role checks passed' ok;
rollback;
