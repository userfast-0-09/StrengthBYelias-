import {siteOrigin} from '../_shared/site.ts';
// Passwords go straight to Auth over HTTPS. No credential logging or password store here.
const origin = siteOrigin();
const headers = {
  'Access-Control-Allow-Origin': origin,
  'Access-Control-Allow-Headers': 'apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Cache-Control': 'no-store', 'Vary': 'Origin',
};
const respond = (status: number, body: unknown) => Response.json(body, {status, headers});
const invalid = () => respond(401, {code:'invalid_credentials'});
const unavailable = () => respond(503, {code:'unavailable'});
const limited = () => respond(429, {code:'rate_limit'});

Deno.serve(async (request: Request) => {
  if (request.headers.get('Origin') !== origin) return respond(403,{code:'origin'});
  if (request.method === 'OPTIONS') return new Response(null,{status:204,headers});
  if (request.method !== 'POST') return respond(405,{code:'method'});
  if (!request.headers.get('content-type')?.startsWith('application/json') ||
      Number(request.headers.get('content-length')) > 1024) return invalid();
  const raw = await request.text();
  if (raw.length > 1024) return invalid();
  let body;
  try { body = JSON.parse(raw); } catch { return invalid(); }
  if (typeof body?.handle !== 'string' || typeof body.password !== 'string' ||
      !body.password || new TextEncoder().encode(body.password).length > 72) return invalid();
  const handle = body.handle.trim().toLowerCase();
  if (!/^[a-z][a-z0-9_-]{2,30}$/.test(handle)) return invalid();

  try {
    const url = Deno.env.get('SUPABASE_URL');
    const apiKey = JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS') || '{}').default || Deno.env.get('SUPABASE_ANON_KEY');
    const secret = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') || '{}').default || Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!url || !apiKey || !secret) return unavailable();
    const adminHeaders: Record<string,string> = {apikey:secret,'Content-Type':'application/json'};
    if (!secret.startsWith('sb_secret_')) adminHeaders.Authorization = 'Bearer '+secret;
    const ip = request.headers.get('x-forwarded-for')?.split(',').pop()?.trim() || 'unknown';
    const hash = await crypto.subtle.digest('SHA-256',new TextEncoder().encode(secret+'|signin|'+ip));
    const bucket = Array.from(new Uint8Array(hash), b=>b.toString(16).padStart(2,'0')).join('');
    const gate = await fetch(url+'/rest/v1/rpc/pt_signin_gate',{
      method:'POST', headers:adminHeaders,body:JSON.stringify({p_bucket:bucket})
    });
    if (!gate.ok) return unavailable();
    if (await gate.json() !== true) return limited();

    const aliases = await fetch(url+'/rest/v1/pt_coach_aliases?select=coach_id&handle=eq.'+encodeURIComponent(handle),{headers:adminHeaders});
    if (!aliases.ok) return unavailable();
    const [alias] = await aliases.json();
    let email=handle+'@members.strenghtbyelias.invalid';
    if (alias) {
      const account = await fetch(url+'/auth/v1/admin/users/'+alias.coach_id,{headers:adminHeaders});
      if (!account.ok) return unavailable();
      const user = await account.json();
      if (!user.email || !user.email_confirmed_at || user.id !== alias.coach_id) return invalid();
      email=user.email;
    }
    const auth = await fetch(url+'/auth/v1/token?grant_type=password', {
      method:'POST', headers:{apikey:apiKey,'Content-Type':'application/json'},
      body:JSON.stringify({email,password:body.password})
    });
    if (auth.status === 429) return limited();
    if (auth.status >= 500) return unavailable();
    if (!auth.ok) return invalid();
    const data = await auth.json();
    if (!data.user?.id || (alias ? data.user.id !== alias.coach_id : data.user.app_metadata?.sbe_account !== 'personal') || !data.access_token || !data.refresh_token) return invalid();
    return respond(200, {
      access_token:data.access_token,refresh_token:data.refresh_token,expires_at:data.expires_at,
      user:{id:data.user.id,email:data.user.email},handle
    });
  } catch {return unavailable();}
});
