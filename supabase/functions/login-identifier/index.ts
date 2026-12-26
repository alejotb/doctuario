// Supabase Edge Function: login-identifier
// Permite iniciar sesión con Correo, Cédula o Teléfono + Contraseña SIN filtrar correos
// ni permitir enumeración de cuentas en el cliente.
//
// Despliegue:
//   supabase functions deploy login-identifier --no-verify-jwt
// Variables automáticas en Supabase Edge Functions:
//   - SUPABASE_URL
//   - SUPABASE_ANON_KEY
//   - SUPABASE_SERVICE_ROLE_KEY

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(payload: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
  });
}

function normalizeDigits(raw: string): string {
  return raw.replace(/[^0-9]/g, '');
}

function normalizePhoneTail(raw: string): string {
  let digits = normalizeDigits(raw);
  if (digits.length > 10 && digits.startsWith('58')) {
    digits = digits.slice(2);
  }
  if (digits.length === 11 && digits.startsWith('0')) {
    digits = digits.slice(1);
  }
  return digits;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS_HEADERS });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Método no permitido' }, 405);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse({ error: 'Configuración del servidor incompleta.' }, 500);
  }

  try {
    const body = await req.json();
    const rawIdentifier = String(body?.identifier ?? '').trim();
    const password = String(body?.password ?? '');

    if (!rawIdentifier || !password) {
      return jsonResponse(
        { error: 'Ingresa tu correo, cédula o teléfono y tu contraseña.' },
        400,
      );
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false },
    });

    const authClient = createClient(supabaseUrl, anonKey, {
      auth: { persistSession: false },
    });

    let resolvedEmail = '';

    if (rawIdentifier.includes('@')) {
      resolvedEmail = rawIdentifier.toLowerCase();
    } else {
      const cedulaDigits = normalizeDigits(rawIdentifier);
      const phoneDigits = normalizePhoneTail(rawIdentifier);

      if (cedulaDigits.length < 5) {
        return jsonResponse(
          { error: 'Credenciales inválidas. Verifica tus datos e intenta de nuevo.' },
          401,
        );
      }

      // 1) Búsqueda exacta usando los índices normalizados en Postgres
      let candidates: Array<{ id: string; email: string | null; cedula: string | null; telefono: string | null }> = [];
      const { data: rpcRows, error: rpcErr } = await adminClient.rpc(
        'resolve_login_identifier',
        {
          p_cedula_digits: cedulaDigits,
          p_phone_digits: phoneDigits,
        },
      );

      if (!rpcErr && Array.isArray(rpcRows)) {
        candidates = rpcRows;
      } else {
        // Respaldo compatible si la migración RPC aún no se ejecutó
        const { data: fallbackRows, error: qErr } = await adminClient
          .from('usuarios')
          .select('id, email, cedula, telefono')
          .or(
            `cedula.ilike.%${cedulaDigits}%,telefono.ilike.%${phoneDigits.slice(-7)}%`,
          )
          .limit(20);
        if (!qErr && Array.isArray(fallbackRows)) {
          candidates = fallbackRows;
        }
      }

      if (candidates.length === 0) {
        return jsonResponse(
          { error: 'Credenciales inválidas. Verifica tus datos e intenta de nuevo.' },
          401,
        );
      }

      const exactMatches = candidates.filter((row) => {
        const rowCed = normalizeDigits(String(row.cedula ?? ''));
        const rowTel = normalizePhoneTail(String(row.telefono ?? ''));
        const matchCedula =
          cedulaDigits.length >= 5 && rowCed.length >= 5 && rowCed === cedulaDigits;
        const matchPhone =
          phoneDigits.length >= 9 && rowTel.length >= 9 && rowTel === phoneDigits;
        return matchCedula || matchPhone;
      });

      if (exactMatches.length === 0) {
        return jsonResponse(
          { error: 'Credenciales inválidas. Verifica tus datos e intenta de nuevo.' },
          401,
        );
      }

      if (exactMatches.length > 1) {
        return jsonResponse(
          {
            error:
              'Encontramos más de una cuenta asociada a este teléfono. Por favor ingresa con tu correo electrónico o cédula.',
          },
          409,
        );
      }

      const matched = exactMatches[0];
      resolvedEmail = String(matched.email ?? '').trim().toLowerCase();

      // Respaldo: obtener correo real desde auth.users si falta en public.usuarios
      if (!resolvedEmail && matched.id) {
        const { data: authUser } = await adminClient.auth.admin.getUserById(
          String(matched.id),
        );
        if (authUser?.user?.email) {
          resolvedEmail = authUser.user.email.trim().toLowerCase();
        }
      }
    }

    if (!resolvedEmail || !resolvedEmail.includes('@')) {
      return jsonResponse(
        { error: 'Credenciales inválidas. Verifica tus datos e intenta de nuevo.' },
        401,
      );
    }

    const { data: signInData, error: signInErr } =
      await authClient.auth.signInWithPassword({
        email: resolvedEmail,
        password,
      });

    if (signInErr || !signInData?.session) {
      const msg = (signInErr?.message ?? '').toLowerCase();
      if (msg.includes('email not confirmed')) {
        return jsonResponse(
          {
            error:
              'Tu correo aún no ha sido confirmado. Revisa tu bandeja de entrada o spam.',
            code: 'email_not_confirmed',
          },
          403,
        );
      }
      return jsonResponse(
        { error: 'Credenciales inválidas. Verifica tus datos e intenta de nuevo.' },
        401,
      );
    }

    // Nunca devolvemos contraseñas ni revelamos correos a terceros no autenticados
    return jsonResponse({
      access_token: signInData.session.access_token,
      refresh_token: signInData.session.refresh_token,
      user_id: signInData.user?.id ?? null,
    });
  } catch (err) {
    console.error('login-identifier error:', err);
    return jsonResponse({ error: 'No se pudo procesar el inicio de sesión.' }, 500);
  }
});
