// Netlify sets URL to the site's primary URL. Never take the canonical URL from a request.
const fs=require('node:fs'),path=require('node:path');
const canonical='https://userfast-0-09.github.io/StrengthBYelias-/';
const target=new URL(process.env.URL||'https://example.invalid');
if(target.protocol!=='https:'||target.href!==target.origin+'/')throw Error('Use an HTTPS site root');
const live=process.env.CONTEXT==='production';
if(live&&!process.env.URL)throw Error('Missing Netlify URL');
const preview=!!process.env.CONTEXT&&!live;
const out=path.resolve(__dirname,'../dist');
fs.rmSync(out,{recursive:true,force:true});
for(const p of ['index.html','home.js','home.css','robots.txt','sitemap.xml','sitemap.txt',
    'ehdot/index.html','tietosuoja/index.html','valmennus/index.html',
    'assets/mark.svg','assets/gym.jpg','assets/barbell.jpg']){
  const dest=path.join(out,p);
  fs.mkdirSync(path.dirname(dest),{recursive:true});
  if(/\.(jpg|svg|css|js)$/.test(p))fs.copyFileSync(p,dest);
  else{
    let s=fs.readFileSync(p,'utf8').replaceAll(canonical,target.href);
    if(preview&&p==='index.html')s=s.replace('<head>','<head><meta name="robots" content="noindex,nofollow">');
    if(preview&&p==='robots.txt')s='User-agent: *\nDisallow: /\n';
    if(preview&&p==='valmennus/index.html')s='<!doctype html><html lang="fi"><meta charset="utf-8"><title>Esikatselu</title><p>Kirjautuminen on käytössä vain varsinaisella sivustolla.</p></html>';
    fs.writeFileSync(dest,s);
  }
}
console.log('Public files built for '+target.origin);
