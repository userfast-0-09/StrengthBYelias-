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
assert.equal((script.match(/location\.replace\(/g)||[]).length,1);
assert(home.includes('<link rel="canonical" href="'+root+'">'));
assert(home.includes('name="google-site-verification"'));
assert(!home.includes('noindex'));
assert.equal((home.match(/<h1>/g)||[]).length,1);
const name=home.match(/<h1>(.*?)<\/h1>/)[1].replace(/<[^>]+>/g,'').trim();
assert.equal(name,'Strength by Elias');
const page=JSON.parse(home.split('<script type="application/ld+json">')[1].split('</script>')[0]);
assert.equal(page.url,root);
assert.equal(page.isPartOf.name,name);
assert.equal(page.isPartOf.url,root);
assert(page.name.startsWith(name+' | ') && home.includes('<title>'+page.name+'</title>'));
assert(home.includes('<meta property="og:url" content="'+root+'">'));
assert(home.includes('<link rel="sitemap" type="application/xml" href="'+root+'sitemap.xml">'));
assert(read('robots.txt').includes('Sitemap: '+root+'sitemap.xml'));
const xml=read('sitemap.xml');
assert(xml.includes('<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'));
const urls=[...xml.matchAll(/<loc>(.*?)<\/loc>/g)].map(m=>m[1]);
assert.deepEqual(urls,[root]);
const modified=xml.match(/<lastmod>(\d{4}-\d{2}-\d{2})<\/lastmod>/)[1];
assert.equal(new Date(modified).toISOString().slice(0,10),modified);
assert.deepEqual(read('sitemap.txt').trim().split('\n'),urls);
assert(home.includes('href="valmennus/?luo=1"'));
assert(app.includes('data-action="register"')&&app.includes('data-form="register"'));
for (const section of ['ehdot','tietosuoja']) {
  assert(home.includes('href="'+section+'/"') && app.includes('href="../'+section+'/"'));
  assert(read(section+'/index.html').includes('noindex,follow'));
}
// Test the actual default and override logic independently of the legacy Pages URL.
function configuredOrigin(value) {
 const src=read('supabase/functions/_shared/site.ts').replace('export function siteOrigin','function siteOrigin');
 return vm.runInNewContext(src+'\nsiteOrigin()', {URL,Deno:{env:{get:k=>k==='SBE_SITE_ORIGIN'?value:undefined}}});
}
assert.equal(configuredOrigin(),'https://strengthbyelias.netlify.app');
// Run the actual legacy entry point. Pages must never send credentials or
// forward arbitrary query strings and URL fragments to another origin.
function oldLogin(suffix) {
 const location=new URL(root+'valmennus/'+suffix),el={innerHTML:''};
 let next=null,clean=null;
 location.replace=url=>{next=url};
 const history={replaceState(a,b,url){clean=url}};
 vm.runInNewContext(script,{location,history,URLSearchParams,document:{getElementById:()=>el}});
 return {next,clean,html:el.innerHTML};
}
const liveLogin=configuredOrigin()+'/valmennus/';
for(const [suffix,screen] of [['',''],['?next=https://example.com',''],['?luo=1&token=private','?luo=1'],['?palautus=1','?palautus=1']]){
 assert.equal(oldLogin(suffix).next,liveLogin+screen);
}
for(const suffix of ['#asiakaskutsu=private','#type=recovery&access_token=private','?error_code=private']){
 const {next,clean,html}=oldLogin(suffix);
 assert.equal(next,null);
 assert.equal(clean,new URL(root).pathname+'valmennus/');
 assert(html.includes('href="'+liveLogin+'"')&&!/private|<form/.test(html));
}
assert.equal(configuredOrigin('https://pt.example.org'),'https://pt.example.org');
for (const invalid of ['https://*.netlify.app','http://pt.example.org','https://pt.example.org/valmennus/','https://name@pt.example.org','https://pt.example.org?next=1']) {
 assert.throws(()=>configuredOrigin(invalid));
}
for(const func of ['pt-admin-setup','pt-coach-login','pt-register']){
 const code=read('supabase/functions/'+func+'/index.ts');
 assert(code.includes('siteOrigin()'));
 assert(code.includes("request.headers.get('Origin')"));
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
for(const suffix of ['?luo=1','?tila=paikallinen','?tila=asiakas#ohjelma=example','?tila=asiakas#avain=example','#asiakaskutsu=example','#setup=example','?palautus=1','#type=recovery&access_token=example','?error_code=otp_expired'])assert.equal(destination(suffix),root+'valmennus/'+suffix);
console.log('Pages OK: same-site routing, search, login origin and CSP.');
