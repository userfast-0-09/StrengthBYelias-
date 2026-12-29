import {siteOrigin} from '../_shared/site.ts';
import { createClient } from 'npm:@supabase/supabase-js@2.120.0';

const appOrigin = siteOrigin();
const headers = {
  'Access-Control-Allow-Origin': appOrigin,
  'Access-Control-Allow-Headers': 'apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Cache-Control': 'no-store',
  'Vary': 'Origin',
};

function response(status: number, body: Record<string, unknown>) {
  return Response.json(body, { status, headers });
}

Deno.serve(async (request: Request) => {
  if (request.headers.get('Origin') !== appOrigin) return response(403, { code: 'origin_not_allowed' });
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
  if (request.method !== 'POST') return response(405, { code: 'method_not_allowed' });

  try {
    const body = await request.text();
    if (body.length > 1024) return response(400, { code: 'invalid_setup' });
    const { token, password, kind } = JSON.parse(body);
    if (kind !== undefined && kind !== 'client') return response(400, { code: 'invalid_setup' });
    const clientInvite = kind === 'client';
    if (typeof token !== 'string' || !/^[a-f0-9]{64}$/.test(token) || typeof password !== 'string') {
      return response(400, { code: 'invalid_setup' });
    }
    const passwordBytes = new TextEncoder().encode(password).length;
    if (passwordBytes < 12 || passwordBytes > 72) return response(400, { code: 'invalid_password' });

    const hash = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(token)));
    const p_hash = Array.from(hash, byte => byte.toString(16).padStart(2, '0')).join('');
    const secret = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') || '{}').default || Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    const url = Deno.env.get('SUPABASE_URL');
    if (!url || !secret) return response(503, { code: 'setup_unavailable' });
    const service = createClient(url, secret, {
      auth: { autoRefreshToken: false, persistSession: false, detectSessionInUrl: false },
    });
    const { data: email, error: lookupError } = await service.rpc(clientInvite ? 'pt_client_invite_email' : 'pt_admin_invite_email', { p_hash });
    if (lookupError) return response(503, { code: 'setup_unavailable' });
    if (typeof email !== 'string') return response(404, { code: 'invalid_setup' });

    const { error } = await service.auth.admin.createUser({
      email, password, email_confirm: true,
      app_metadata: clientInvite ? { pt_client_invitation: p_hash } : { pt_admin_invitation: p_hash },
    });
    if (error) return response(409, { code: 'setup_failed' });
    return response(200, { ok: true });
  } catch {
    return response(400, { code: 'invalid_setup' });
  }
});
