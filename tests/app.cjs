// Run from repository root with Node 22 or newer. No service credentials are required.
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const html=fs.readFileSync('valmennus/index.html','utf8');
const src=html.split('<script id="app-logic">')[1].split('</script>')[0];
const intro=src.slice(0,src.lastIndexOf('})();'));
const memory=new Map();
const storage={getItem:k=>memory.get(k)??null,setItem:(k,v)=>memory.set(k,v),removeItem:k=>memory.delete(k)};
function context(mode,fetch){
  const element=()=>({textContent:'',innerHTML:'',addEventListener(){},focus(){},showModal(){},close(){},querySelector(){return element()},replaceChildren(){}});
  const nodes=Object.fromEntries(['app','toast','modal','page','shared-program','cloud-config','import-file'].map(s=>[s,element()]));
  nodes['cloud-config'].textContent='{"url":"https://example.supabase.co","publishableKey":"sb_publishable_test"}';
  const document={documentElement:{dataset:{}},addEventListener(){},getElementById:k=>nodes[k],querySelector:()=>nodes.select??=element()};
  return {fetch,afterFetch:()=>new Promise(resolve=>setImmediate(resolve)),history:{replaceState(a,b,url){this.cleaned=url}},crypto:globalThis.crypto,URLSearchParams,URL,TextEncoder,TextDecoder,console,assert,document,localStorage:storage,sessionStorage:storage,location:new URL('https://example.org/'+mode),confirm:()=>true,clearTimeout,setTimeout:()=>0,clearInterval,btoa,atob,FormData:class{constructor(f){return new Map(Object.entries(f.fields))}}};
}
async function test(mode,fn,fetch){
 const code=intro+'return ('+fn.toString()+')();})();';
 return vm.runInNewContext(code,context(mode,fetch));
}
(async()=>{
 await test('?tila=paikallinen',async()=>{
   assert.match(app.innerHTML,/Lisää asiakas/);
   assert.equal(monday('2026-12-20'),'2026-12-14');
   const client={id:uid(),name:'<Asiakas>',goal:'a',date:today(),assignments:[],logs:[]};
   assert(await save({...state,clients:[client]}));
   for(const k of ['two','three','home']){
     extraTemplate(k);
     assert(draft.workouts.every(w=>w.exercises.every(e=>e.name)));
     await saveProgram();
   }
   assert.equal(state.programs.length,3);
   pendingAssignment=client.id;
   editProgram('',true);
   await saveProgram();
   assert.equal(active,'client');assert.equal(activeClient,client.id);
   assert.equal(document.querySelector('select').value,state.programs.at(-1).id);
   assert.equal(pendingAssignment,'');
   assert.equal(lookup(client.id).assignments.length,0);
   assert.match(plannedMeals({breakfast:'<oats>',supper:'Leipä'}),/Aamupala.*&lt;oats&gt;.*Iltapala.*Leipä/);
   await assignProgram({dataset:{id:client.id},fields:{program:state.programs[0].id}});
   assert.equal(state.clients[0].assignments.length,1);
   openView('client',client.id);
   assert(!app.innerHTML.includes('<Asiakas>'));
   section='calendar'; calendarDate=offset(today(),1); editRecord('event',client.id);
   assert(modal.innerHTML.includes('value="'+calendarDate+'"'));
   section='training';
   assert.equal(setSummary([[20,10],[22.5,8]]).volume,380);
   assert.equal(setSummary([[20,10],[22.5,8]]).actual,'20×10 22.5×8');
   assert.match(setFields({sets:'3'}),/data-volume/);
   assert.match(mealCalculator(),/data-grams/);
   const fields={date:today(),title:'<test>',amount:'59',minutes:'45',time:'12:00',status:'booked',weight:'75',energy:'4',recovery:'3',text:'Good',h1:'daily',kcal:'799',steps:'1234'};
   for(const kind of Object.keys(types)){
     editRecord(kind,client.id);
     assert.match(modal.innerHTML,/data-form="journal"/);
     const f={dataset:{kind,client:client.id,v:'0'},fields:{...fields,repeat:kind==='event'?'3':'1'},querySelector:()=>({}),closest:()=>({close(){}})};
     await saveRecord(f);
     assert(records(kind).length>0,kind);
   }
   assert.equal(records('event').length,3);
   assert.equal(agenda(today(),today()).length,1);
   assert.equal(records('check')[0].p.text,'Good');
   assert.match(progressView(client.id,[]),/polyline/);
   assert.match(diet(client.id),/799/);
   await changeRow('paid',records('fee')[0].id);
   assert.equal(records('fee')[0].p.paid,today());
   for(language of ['fi','en']){
     for(const k of ['dashboard','calendar','billing','programs','clients','backup']){openView(k);assert(!app.innerHTML.includes('undefined'),k)}
     openView('client',client.id);
     for(section of ['training','nutrition','report','calendar','day','results','private']){
       render();assert.doesNotMatch(app.innerHTML,/<test>|undefined|NaN/);
     }
   }
   await changeRow('remove',records('note')[0].id);
   assert.equal(records('note').length,0);
   assert.equal(state.entries.length,11);
 });
 await test('?tila=paikallinen',async()=>{assert.equal(state.entries.length,11);assert.equal(state.clients.length,1);assert.equal(storageProblem,false);});
 await test('valmennus/',async()=>{
   assert.match(app.innerHTML,/Strength by Elias -salasana/);
   assert.match(app.innerHTML,/autocomplete="current-password"/);
   const feedback={},submit={},user={id:uid(),email:'ava@example.invalid'};
   const form={fields:{email:'  AvA ',password:'test-fixture'},querySelector:s=>s==='#auth-feedback'?feedback:submit};
   const calls=[];
   cloudRequest=async (path,body,access,method)=>{
     calls.push({path,body,access,method});
     if(path.includes('logout')||path==='/auth/v1/user')return null;
     return {user,access_token:'access',refresh_token:'refresh',expires_at:Math.floor(Date.now()/1000)+3600};
   };
   rpc=async name=>name==='pt_session_state'?'coach':name==='pt_workspace_read'?{data:{version:1,clients:[],programs:[]},revision:0,logs:[]}:{team:[user.email],items:[]};
   await signIn(form);
   assert.equal(calls[0].path,'/functions/v1/pt-coach-login');
   assert.equal(calls[0].body.handle,'ava');
   assert(authorized&&journalReady);assert.match(app.innerHTML,/Oma tili/);
   assert(!sessionStorage.getItem(sessionKey()).includes(form.fields.password));
   accountView();assert.match(modal.innerHTML,/Nykyinen salasana/);
   const change={fields:{current:form.fields.password,password:'new-fixture-value',repeat:'wrong'},querySelector:()=>({}),reset(){}};
   await changePassword(change);assert.equal(calls.length,1);
   change.fields.repeat=change.fields.password;
   await changePassword(change);
   assert.equal(calls[1].body.email,user.email);assert.equal(calls[2].method,'PUT');
   assert.equal(calls[3].path,'/auth/v1/logout?scope=global');assert.equal(calls[4].path,'/auth/v1/logout?scope=local');
   assert(!session&&!authorized);assert.equal(sessionStorage.getItem(sessionKey()),null);
   form.fields.email=user.email;
   await signIn(form);assert.equal(calls[5].path,'/auth/v1/token?grant_type=password');
   await signOut();assert(!session);
   cloudRequest=async()=>{throw Object.assign(Error(),{status:429})};
   await signIn(form);assert(!feedback.hidden);assert.match(feedback.textContent,/Liikaa/);assert(!submit.disabled);
 });
 await test('valmennus/',async()=>{
   const user={id:uid()}, feedback={}, input={select(){this.selected=true}};
   const form={fields:{code:'001234'},querySelector:selector=>selector==='[name=code]'?input:{}};
   document.querySelector=()=>feedback;
   session={user,access_token:'test',expires_at:Date.now()/1000+3600};
   const pending={id:'pending',factor_type:'totp',status:'unverified',friendly_name:'Strength by Elias'};
   gate={stage:'enroll',id:pending.id,secret:'old-test-key'};
   const requests=[];
   cloudRequest=async (path,body,access,method)=>{
     requests.push([path,method]);
     if(path.endsWith('/challenge'))return {id:'challenge'};
     if(path.endsWith('/verify'))throw Object.assign(Error(),{status:422});
     if(path.endsWith('/user'))return {factors:[pending,{...pending,id:'other',friendly_name:'Another app'}]};
     if(method==='DELETE')return {};
     throw Error('offline');
   };
   await mfa(form);
   assert.match(feedback.textContent,/uusinta koodia/);
   assert(input.selected&&!authorized&&gate.id===pending.id&&!syncing);
   await mfa(form,true);
   assert.equal(gate.stage,'enroll');assert(!gate.id&&!gate.secret);
   assert.doesNotMatch(app.innerHTML,/old-test-key|name="code"/);
   assert.match(feedback.textContent,/Liittäminen ei onnistunut/);
   assert.deepEqual(requests.filter(r=>r[1]==='DELETE'),[['/auth/v1/factors/pending','DELETE']]);
   // A concurrent setup finished before this tab could submit.
   pending.status='verified';requests.length=0;rpc=async()=> 'verify';
   await mfa(form);
   assert.equal(gate.stage,'verify');assert(!authorized);
   assert.deepEqual(requests,[['/auth/v1/user','GET']]);
   assert.doesNotMatch(app.innerHTML,/replace-setup|copy-setup/);
   clearCloudSession();
 });
 await test('',async()=>{
   assert.match(app.innerHTML,/Kirjaudu sisään/);
   const id=uid();
   session={user:{id:uid()}};
   rpc=async(name,args)=>{
     if(name==='pt_workspace_read')throw Object.assign(Error(),{status:403});
     if(name==='pt_portal_read')return {name:'Asiakas',chat:true,logs:[]};
     if(name==='pt_journal_read')return {client:id,items:[{id:uid(),client:id,kind:'check',v:1,date:today(),mine:true,updated:'2026',p:{text:'<bad>'}}]};
     throw Error(name);
   };
   await readSignedInState();
   assert(journalReady);assert.equal(portal.id,id);
   for(section of ['training','calendar','report','nutrition','day','results']){
     render();assert.doesNotMatch(app.innerHTML,/Vain PT|<bad>|undefined/);
   }
   editRecord('day',id);
   clearCloudSession();assert.equal(journal.length,0);
   session={user:{id:uid()}};
   rpc=async(name)=>name==='pt_workspace_read'?{data:{version:1,clients:[],programs:[]},revision:0,logs:[]}:{team:['a@example.invalid','b@example.invalid'],items:[]};
   await readSignedInState();openView('backup');assert.match(app.innerHTML,/a@example.invalid/);
 });
 await test('#access_token=fixture-only&refresh_token=ignored&type=recovery',async()=>{
   assert.doesNotMatch(app.innerHTML,/name="password"/);
   await afterFetch();
   assert.match(app.innerHTML,/data-form="reset-password"/);
   assert.match(app.innerHTML,/customer@example.invalid/);
   assert.doesNotMatch(app.innerHTML,/fixture-only|data-form="sign-in"|data-form="verify-recovery"/);
   assert.equal(history.cleaned,'https://example.org/');
   assert(!session);
   const actions=[];
   cloudRequest=async(path,payload,access,method)=>{ actions.push([path,method,access]);return {}; };
   const value='fixture-value-only';
   await resetPassword({querySelector:()=>({}),fields:{password:value,repeat:value}});
   assert.equal(actions[0][0],'/auth/v1/user');assert.equal(actions[0][1],'PUT');
   assert.equal(actions[0][2],'fixture-only');assert(!recoveryAccess);
   assert.match(app.innerHTML,/data-form="sign-in"/);
 },async(url,options)=>{
   assert.equal(url,'https://example.supabase.co/auth/v1/user');
   assert.equal(options.method,'GET');assert.equal(options.body,undefined);
   assert.equal(options.headers.Authorization,'Bearer fixture-only');
   assert.equal(options.redirect,'error');assert.equal(options.credentials,'omit');
   return {ok:true,text:async()=>JSON.stringify({id:'stub',email:'customer@example.invalid'})};
 });
 await test('#type=recovery&access_token=invalid',async()=>{
   await afterFetch();
   assert.match(app.innerHTML,/Pyydä uusi linkki/);
   assert.doesNotMatch(app.innerHTML,/name="password"/);
   assert(!recoveryAccess);
 },async()=>({ok:false,status:401,json:async()=>({})}));
 await test('#type=recovery&access_token=recover',async()=>{
   await afterFetch();
   assert.match(app.innerHTML,/retry-recovery/);
   assert.doesNotMatch(app.innerHTML,/name="password"/);
   cloudRequest=async()=>({id:'stub',email:'<example>@example.invalid'});
   await checkRecovery();
   assert.match(app.innerHTML,/data-form="reset-password"/);
   assert.doesNotMatch(app.innerHTML,/<example>/);
 },async()=>{throw new Error('offline')});
 await test('#setup=malformed',async()=>{
   assert.doesNotMatch(app.innerHTML,/name="password"/);
   assert.equal(history.cleaned,'https://example.org/');
 });
 await test('#asiakaskutsu='+'a'.repeat(64),async()=>{
   assert.match(app.innerHTML,/data-form="setup-admin"/);
   assert.equal(history.cleaned,'https://example.org/');
 });
 await test('#error=access_denied&error_code=otp_expired',async()=>{
   assert.match(app.innerHTML,/Pyydä uusi linkki/);
   assert.equal(history.cleaned,'https://example.org/');
   assert.doesNotMatch(app.innerHTML,/data-form="reset-password"/);
 });
 await test('?error=access_denied&error_code=otp_expired&error_description=expired',async()=>{
   assert.match(app.innerHTML,/Pyydä uusi linkki/);
   assert.equal(history.cleaned,'https://example.org/');
   assert.doesNotMatch(app.innerHTML,/data-form="reset-password"/);
 });
 await test('StrengthBYelias-/index.html?palautus=liita#ignored',async()=>{
   assert.match(app.innerHTML,/data-form="recover"/);
   assert.doesNotMatch(app.innerHTML,/resetLink|type="password"/);
   let dest;
   cloudRequest=async path=>{dest=new URL(path,cloud.origin).searchParams.get('redirect_to');return {};};
   await recoverAccount({querySelector:()=>({}),fields:{email:'demo@example.invalid'}});
   assert.equal(dest,'https://example.org/StrengthBYelias-/');
 });
 await test('?palautus=1',async()=>{
   const feedback={};let dest;
   cloudRequest=async(path)=>{dest=new URL(path,cloud.origin).searchParams.get('redirect_to');return {};};
   await recoverAccount({querySelector:selector=>selector==='#auth-feedback'?feedback:{},fields:{email:'demo@example.invalid'}});
   assert.equal(dest,'https://example.org/');
   assert.match(feedback.textContent,/Avaa uusimman/);
   assert.match(app.innerHTML,/data-form="recover"/);
   assert.doesNotMatch(app.innerHTML,/resetLink|type="password"|verify-recovery/);
 });
 await test('?tila=asiakas',async()=>{assert.match(app.innerHTML,/Treeninäkymä/);assert.doesNotMatch(app.innerHTML,/Vain PT|Asiakkaat/);});
 console.log('Passed: templates, assignment, journal CRUD and persistence, calendar, billing, reports, nutrition, progress, FI/EN, portal, sign out and admin roles');
})().catch(err=>{console.error(err);process.exitCode=1});
