import {siteOrigin} from '../_shared/site.ts';
import {createClient} from 'npm:@supabase/supabase-js@2.120.0';
const origin = siteOrigin();
const headers = {'Access-Control-Allow-Origin':origin,'Access-Control-Allow-Headers':'apikey, content-type','Access-Control-Allow-Methods':'POST, OPTIONS','Cache-Control':'no-store','Vary':'Origin'};
const reply = (status:number,code:string) => Response.json({code},{status,headers});
Deno.serve(async (request: Request) => {
  if(request.headers.get('Origin') !== origin) return reply(403,'origin');
  if(request.method==='OPTIONS') return new Response(null,{status:204,headers});
  if(request.method!=='POST') return reply(405,'method');
  try {
    if(!request.headers.get('content-type')?.startsWith('application/json'))return reply(400,'input');
    const raw=await request.text();
    if(raw.length>1500) return reply(400,'input');
    const {username,password,recovery,previous}=JSON.parse(raw);
    if(typeof recovery!=='string'||!/^[a-f0-9]{48}$/.test(recovery)|| (previous!==undefined&&(typeof previous!=='string'||!/^[a-f0-9]{48}$/.test(previous)||previous===recovery))||
       typeof password!=='string'|| password.length<12 || new TextEncoder().encode(password).length>72) return reply(400,'input');
    const secret=JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS')||'{}').default || Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    const url=Deno.env.get('SUPABASE_URL');
    if(!url||!secret)return reply(503,'unavailable');
    const service=createClient(url,secret,{auth:{persistSession:false,autoRefreshToken:false}});
    const ip=request.headers.get('x-forwarded-for')?.split(',').pop()?.trim() || 'unknown';
    const bytes=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(secret+ip));
    const bucket=Array.from(new Uint8Array(bytes),b=>b.toString(16).padStart(2,'0')).join('');
    const gate=await service.rpc('pt_register_gate',{p_bucket:bucket});
    if(gate.error) return reply(503,'unavailable');
    if(!gate.data) return reply(429,'rate_limit');
    const hash=async(code:string)=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(code))),b=>b.toString(16).padStart(2,'0')).join('');
    const next=await hash(recovery);
    if(previous){
      const old=await hash(previous);
      const {data:member,error}=await service.rpc('pt_recover_member',{p_digest:old});
      if(error||!member)return reply(400,'invalid_key');
      const rotate=async(from:string,to:string)=>service.rpc('pt_rotate_key',{p_member:member,p_old:from,p_new:to});
      const claim=await rotate(old,next);
      if(claim.error||!claim.data)return reply(400,'invalid_key');
      const result=await service.auth.admin.updateUserById(member,{password});
      if(result.error){
        await rotate(next,old);
        return reply(400,'password_failed');
      }
      return reply(200,'updated');
    }
    if(typeof username!=='string'|| !/^[a-z][a-z0-9_-]{3,30}$/.test(username))return reply(400,'input');
    const {data:reserved,error:check}=await service.from('pt_coach_aliases').select('handle').eq('handle',username).maybeSingle();
    if(check) return reply(503,'unavailable');
    if(reserved||['admin','coach','support','valmentaja','strengthbyelias'].includes(username)) return reply(409,'unavailable');
    // Username-only users have no verified contact address. The reserved .invalid
    // namespace is internal to Auth, never used for mail or matching invitations.
    const {data:created,error}=await service.auth.admin.createUser({email:username+'@members.strenghtbyelias.invalid',password,email_confirm:true,app_metadata:{sbe_account:'personal',sbe_initial_digest:next}});
    if(error||!created.user) return reply(error?.code==='email_exists'||error?.status===422?409:503,'signup_failed');
    return reply(201,'created');
  } catch {return reply(400,'input');}
});
