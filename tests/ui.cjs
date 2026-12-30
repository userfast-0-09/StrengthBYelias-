// Run from the repository root with Playwright and Chromium. Tests only local
// build files, with no external network, real credentials or hosted data.
const {chromium}=require('playwright');
const fs=require('node:fs'),assert=require('node:assert/strict');
const root='https://ui.example.invalid/';
const app=root+'valmennus/';
const auth=JSON.parse(fs.readFileSync('dist/valmennus/index.html','utf8').split('<script id="cloud-config" type="application/json">')[1].split('</script>')[0]).url;
const session={user:{id:'person',email:'case@example.invalid'},access_token:'test',refresh_token:'test',expires_at:Date.now()/1000+3600};
async function check(browser,width,height,en){
 const p=await browser.newPage({viewport:{width,height},hasTouch:width<1000,colorScheme:en?'dark':'light'});
 p.setDefaultTimeout(4000);
 const errors=[],unhandled=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error')errors.push(e.text())});
 let workouts=[],registered=false,oldkey,stage='personal',closed=false;
 let factor=null, issued=0, removed=[];
 await p.addInitScript(()=>{
   Object.defineProperty(navigator,'clipboard',{value:{writeText:async key=>{
     if(window.denyCopyForTest)throw Error('denied');
     window.copiedForTest=key;
   }}});
 });
 await p.route('**/*',async r=>{
  const req=r.request(),url=new URL(req.url()),path=url.pathname;
  if(url.origin+'/'===root){
    const file='dist'+path+(path.endsWith('/')?'index.html':'');
    if(fs.existsSync(file))return r.fulfill({path:file});
  }
  if(url.origin===auth){
    const ok=json=>r.fulfill({json,headers:{'Access-Control-Allow-Origin':root.slice(0,-1)}});
    const body=req.postDataJSON()||{};
    switch(path){
      case '/auth/v1/settings':return ok({external:{email:true}});
      case '/functions/v1/pt-register':
        assert.match(body.recovery,/^[a-f0-9]{48}$/);
        if(registered)assert.equal(body.previous,oldkey);
        else assert.equal(body.username,'sample01');
        registered=true;oldkey=body.recovery;
        return ok({code:'created'});
      case '/functions/v1/pt-coach-login':
      case '/auth/v1/token':return ok(session);
      case '/rest/v1/rpc/pt_session_state':return ok(stage);
      case '/rest/v1/rpc/pt_diary':
        if(body.entry)workouts=[body.entry];
        return ok(workouts);
      case '/rest/v1/rpc/pt_close_personal':closed=true;return ok(null);
      case '/auth/v1/logout':return ok({});
      case '/auth/v1/user':return ok({factors:factor?[factor]:[]});
      case '/auth/v1/factors':
        assert(!factor);
        factor={...body,id:'totp'+(++issued),status:'unverified'};
        return ok({id:factor.id,totp:{secret:'mock-setup-key-'+issued,qr_code:'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100"></svg>'}});
      case '/auth/v1/factors/totp1':
        assert.equal(req.method(),'DELETE');assert.equal(factor.status,'unverified');
        removed.push(factor.id);factor=null;return ok({});
      case '/auth/v1/factors/totp2/challenge':return ok({id:'challenge'});
      case '/auth/v1/factors/totp2/verify':
        assert.equal(body.code,'012345');assert.equal(body.challenge_id,'challenge');
        factor.status='verified';stage='renew';return ok(session);
    }
  }
  unhandled.push(path);return r.abort();
 });
 const click=key=>p.click('[data-action="'+key+'"]'),submit=key=>p.click('[data-form="'+key+'"] [type=submit]');
 const fill=(name,v)=>p.fill('[name="'+name+'"]',v);
 const layout=async name=>{
   const [outer,inner]=await p.evaluate(()=>[document.documentElement.scrollWidth,innerWidth]);
   assert(outer<=inner+1,name+' overflow '+outer+' at '+width);
 };
 const password='sample-only-1284';
 const passwordPair=async()=>{await fill('password',password);await fill('repeat',password)};
 const signin=async()=>{await fill('email','sample01');await fill('password',password);await submit('sign-in')};
 try{
  await p.goto(root);
  if(en)await p.click('#lang');
  await layout('home');
  await p.click('.login');
  const join=p.locator('[data-action=register]');
  assert.equal(await join.innerText(),en?'Create account':'Luo käyttäjä');
  assert((await join.boundingBox()).height>=44);
  await layout('login');await click('register');await layout('register');
  await click('login');await p.goto(root);await p.click('a.cta');
  await fill('username','Sample01');await passwordPair();await fill('repeat',password+'1');
  await submit('register');
  assert(!registered);
  assert((await p.innerText('form [role=status]')).trim());
  await fill('repeat',password);await submit('register');
  const k=await p.innerText('code.key');
  assert.equal(k,oldkey);await layout('recovery');
  await click('continue-account');await fill('exercise','Test lift');await fill('result','3 x 8');await submit('diary');
  await p.waitForSelector('article.entry');await layout('diary');
  assert(!(await p.evaluate(code=>[JSON.stringify(sessionStorage),JSON.stringify(localStorage),location.href].some(v=>v.includes(code)),k)));
  await p.reload();await p.waitForSelector('article.entry');await click('sign-out');
  await click('forgot');await click('key-recovery');await fill('previous',k);await passwordPair();
  await submit('register');assert.notEqual(await p.innerText('code.key'),k);
  await click('continue-account');await signin();
  await p.waitForSelector('article.entry');await click('account');await click('close-personal');
  await fill('current',password);await submit('close-account');
  await p.waitForSelector('[data-form=sign-in]');assert(closed);
  stage='enroll';await signin();await submit('mfa');
  await p.waitForSelector('.pairing');await layout('setup');
  assert(!await p.isVisible('.pairing code'));assert(!await p.isVisible('.factor'));
  await click('copy-setup');assert.equal(await p.evaluate(()=>window.copiedForTest),'mock-setup-key-1');
  await p.evaluate(()=>{window.denyCopyForTest=true});
  await click('copy-setup');assert.match(await p.innerText('.setup-feedback'),/käsin|manually/);
  assert(!await p.isVisible('.pairing code'));
  await p.locator('.pairing summary').first().click();await p.waitForSelector('.factor');
  assert(await p.locator('.factor').evaluate(el=>el.naturalWidth>0));await layout('qr');
  await p.locator('.pairing summary').last().click();assert(!await p.isVisible('.factor'));
  assert.equal(await p.innerText('.pairing code'),'mock-setup-key-1');await layout('manual setup');
  p.once('dialog',d=>d.dismiss());await click('replace-setup');assert.equal(issued,1);
  p.once('dialog',d=>d.accept());await click('replace-setup');
  await p.getByText('mock-setup-key-2').waitFor({state:'attached'});
  assert.deepEqual(removed,['totp1']);assert(!await p.isVisible('.pairing code'));
  assert(!(await p.evaluate(()=>[JSON.stringify(sessionStorage),JSON.stringify(localStorage),location.href].some(v=>v.includes('mock-setup-key')))));
  await fill('code','012 345');await submit('mfa');
  await p.waitForSelector('[data-form=change-password]');await layout('renew');
  await click('sign-out');
  stage='verify';await signin();await p.waitForSelector('[name=code]');
  assert.equal(await p.locator('.pairing,[data-action=replace-setup]').count(),0);
  await fill('code','012345');await submit('mfa');await p.waitForSelector('[data-form=change-password]');
  assert.deepEqual(removed,['totp1']);assert.equal(issued,2);await click('sign-out');
  for(const path of ['tietosuoja/','ehdot/']){
    await p.goto(root+path);await layout(path);
    assert.equal(await p.locator('html').getAttribute('lang'),en?'en':'fi');
  }
  assert.deepEqual(errors,[]);assert.deepEqual(unhandled,[]);
  console.log('UI OK',width,height,en?'EN':'FI','sign-up, login, reset, private diary, delete, coach MFA, legal pages');
 }catch(e){console.error(width,unhandled,errors,await p.locator('h1').allTextContents(),await p.locator('[role=status]').allTextContents());throw e}
 finally{await p.close()}
}
(async()=>{
 const options=process.env.CHROMIUM_PATH?{executablePath:process.env.CHROMIUM_PATH}:{};
 const browser=await chromium.launch(options);
 try{for(const dims of [[360,760,false],[390,844,true],[768,1024,false],[1440,900,true]])await check(browser,...dims)}
 finally{await browser.close()}
})().catch(err=>{console.error(err.message);process.exitCode=1});
