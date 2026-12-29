// Exactly one production origin. During a verified host change set
// SBE_SITE_ORIGIN to the HTTPS origin. No wildcard subdomains or credentials.
export function siteOrigin(){
  const raw=Deno.env.get('SBE_SITE_ORIGIN')||'https://userfast-0-09.github.io';
  const url=new URL(raw);
  if(url.protocol!=='https:'||raw!==url.origin)throw Error('Invalid site origin');
  return raw;
}
