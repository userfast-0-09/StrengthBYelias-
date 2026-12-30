// The production site, never a deploy preview or another Netlify tenant.
// For a future verified domain use SBE_SITE_ORIGIN without a path.
export function siteOrigin(){
  const raw=Deno.env.get('SBE_SITE_ORIGIN')||'https://strengthbyelias.netlify.app';
  const url=new URL(raw);
  if(url.protocol!=='https:'||raw!==url.origin||url.hostname.includes('*'))throw Error('Invalid site origin');
  return raw;
}
