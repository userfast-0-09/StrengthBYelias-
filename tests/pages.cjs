// Run from the project root. Only --update changes the approved app script hash.
const fs=require('node:fs'),vm=require('node:vm'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const root='https://userfast-0-09.github.io/StrengthBYelias-/';
const read=p=>fs.readFileSync(p,'utf8').replace(/\r\n?/g,'\n');
const appPath='valmennus/index.html';
const home=read('index.html');
let app=read(appPath);
const script=app.split('<script id="app-logic">')[1].split('</script>')[0];
const allowed="'sha256-"+crypto.createHash('sha256').update(script).digest('base64')+"'";
if (process.argv.includes('--update')) {
  app=app.replace(/script-src 'sha256-[^']+'/, 'script-src '+allowed);
  fs.writeFileSync(appPath,app);
}
const policy=app.match(/<meta http-equiv="Content-Security-Policy" content="([^"]+)"/)[1];
const cfg=JSON.parse(app.split('<script id="cloud-config" type="application/json">')[1].split('</script>')[0]);
assert(policy.includes("script-src "+allowed+";"),'Review changes, then run node tests/pages.cjs --update');
assert(policy.includes("form-action 'none';") && policy.includes('connect-src '+cfg.url+';'));
assert(app.includes('content="noindex,nofollow,noarchive"'));
assert(!/location\.replace\(/.test(app));
assert(home.includes('<link rel="canonical" href="'+root+'">'));
assert(home.includes('name="google-site-verification"'));
assert(!home.includes('noindex'));
assert(read('robots.txt').includes('Sitemap: '+root+'sitemap.xml'));
const urls=[...read('sitemap.xml').matchAll(/<loc>(.*?)<\/loc>/g)].map(m=>m[1]);
assert.deepEqual(urls,[root]);
assert.deepEqual(read('sitemap.txt').trim().split('\n'),urls);
for(const func of ['pt-admin-setup','pt-coach-login']){
 const code=read('supabase/functions/'+func+'/index.ts');
 assert(code.includes("'"+new URL(root).origin+"'"));
 assert(code.includes("request.headers.get('Origin') !=="));
}
const route=home.match(/<script>([\s\S]*?)<\/script>/)[1];
function destination(suffix){
 const location=new URL(root+suffix);
 let target=null;
 location.replace=url=>{target=new URL(url,location).href};
 vm.runInNewContext(route,{location,URLSearchParams});
 return target;
}
for(const suffix of ['','?utm_source=example','#valmennus','#aloitus'])assert.equal(destination(suffix),null);
for(const suffix of ['?tila=paikallinen','?tila=asiakas#ohjelma=example','?tila=asiakas#avain=example','#asiakaskutsu=example','#setup=example','?palautus=1','#type=recovery&access_token=example','?error_code=otp_expired'])assert.equal(destination(suffix),root+'valmennus/'+suffix);
console.log('Pages OK: same-site routing, search, login origin and CSP.');
