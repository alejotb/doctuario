// Supabase Edge Function: access-shared-exam
// Controla el acceso público seguro a exámenes médicos compartidos con:
//   - Vigencia temporal (expira_en)
//   - Límite atómico de aperturas (max_aperturas)
//   - PIN opcional con hash SHA-256 salted y bloqueo tras 5 intentos fallidos
//   - Revocación instantánea
//   - Registro completo de auditoría (examenes_enlaces_auditoria)
//   - Emisión de Signed URL efímera de 5 minutos (300s) sobre bucket privado 'examenes'
//
// Despliegue:
//   supabase functions deploy access-shared-exam --no-verify-jwt

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const MAX_PIN_ATTEMPTS = 5;
const EPHEMERAL_URL_TTL_SECONDS = 300; // 5 minutos

function jsonResponse(payload: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
  });
}

async function sha256Hex(input: string): Promise<string> {
  const encoded = new TextEncoder().encode(input);
  const hashBuf = await crypto.subtle.digest('SHA-256', encoded);
  return Array.from(new Uint8Array(hashBuf))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function extractStoragePath(rawUrl: string): string {
  const trimmed = rawUrl.trim();
  const marker = '/examenes/';
  const idx = trimmed.indexOf(marker);
  const rawPath = idx >= 0
    ? trimmed.slice(idx + marker.length).split('?')[0]
    : trimmed.split('?')[0];
  try {
    return decodeURIComponent(rawPath);
  } catch {
    return rawPath;
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS_HEADERS });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Método no permitido' }, 405);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse({ error: 'Configuración del servidor incompleta.' }, 500);
  }

  try {
    const body = await req.json();
    const action = String(body?.action ?? 'inspect').trim().toLowerCase();
    const token = String(body?.token ?? '').trim();
    const pin = String(body?.pin ?? '').trim();

    if (!token || token.length < 16) {
      return jsonResponse({ status: 'not_found', error: 'Enlace inválido.' }, 404);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false },
    });

    const forwardedFor = req.headers.get('x-forwarded-for') ?? 'unknown';
    const clientIp = forwardedFor.split(',')[0].trim();
    const ipHash = (await sha256Hex(`doctuario-ip:${clientIp}`)).slice(0, 16);
    const userAgent = (req.headers.get('user-agent') ?? 'Desconocido').slice(0, 180);

    const { data: link, error: linkErr } = await admin
      .from('examenes_enlaces_compartidos')
      .select('*')
      .eq('token', token)
      .maybeSingle();

    if (linkErr || !link) {
      return jsonResponse({ status: 'not_found', error: 'Este enlace no existe.' }, 404);
    }

    const { data: exam } = await admin
      .from('examenes_medicos')
      .select('*')
      .eq('id', link.id_examen)
      .maybeSingle();

    const now = new Date();
    const expiraEn = new Date(link.expira_en);
    const isExpired = now >= expiraEn;
    const isRevoked = Boolean(link.revocado);
    const isExhausted = Number(link.aperturas_actuales ?? 0) >= Number(link.max_aperturas ?? 1);
    const isPinLocked = Number(link.intentos_pin_fallidos ?? 0) >= MAX_PIN_ATTEMPTS;
    const requiresPin = Boolean(link.pin_hash && String(link.pin_hash).length > 0);

    const baseMeta = {
      titulo_examen: exam?.titulo ?? 'Estudio clínico',
      tipo_examen: exam?.tipo_examen ?? 'General',
      formato: exam?.formato ?? null,
      fecha_estudio: exam?.fecha_estudio ?? null,
      expira_en: link.expira_en,
      aperturas_actuales: link.aperturas_actuales,
      max_aperturas: link.max_aperturas,
      requires_pin: requiresPin,
      etiqueta_destinatario: link.etiqueta_destinatario ?? null,
    };

    const resolveStatus = () => {
      if (isRevoked) return 'revoked';
      if (isExpired) return 'expired';
      if (isPinLocked) return 'pin_locked';
      if (isExhausted) return 'exhausted';
      return 'active';
    };

    const status = resolveStatus();

    // Acción 1: Inspeccionar estado del enlace sin consumir apertura
    if (action === 'inspect') {
      return jsonResponse({ status, ...baseMeta }, 200);
    }

    // Acción 2: Desbloquear y obtener URL efímera
    if (action !== 'unlock') {
      return jsonResponse({ error: 'Acción no soportada.' }, 400);
    }

    if (status !== 'active') {
      const eventMap: Record<string, string> = {
        revoked: 'revocado',
        expired: 'expirado',
        exhausted: 'bloqueado_limite',
        pin_locked: 'bloqueado_pin',
      };
      await admin.from('examenes_enlaces_auditoria').insert({
        id_enlace: link.id,
        id_examen: link.id_examen,
        evento: eventMap[status] ?? 'revocado',
        ip_hash: ipHash,
        user_agent: userAgent,
        detalle: `Intento de acceso rechazado (${status})`,
      });
      return jsonResponse({ status, ...baseMeta, error: 'El enlace ya no está disponible.' }, 403);
    }

    // Validar PIN si está configurado
    if (requiresPin) {
      if (!pin) {
        return jsonResponse(
          { status: 'pin_required', ...baseMeta, error: 'Ingresa el PIN de seguridad.' },
          401,
        );
      }
      const computedHash = await sha256Hex(`${link.pin_salt ?? ''}:${pin}`);
      if (computedHash !== String(link.pin_hash)) {
        const nextFails = Number(link.intentos_pin_fallidos ?? 0) + 1;
        await admin
          .from('examenes_enlaces_compartidos')
          .update({ intentos_pin_fallidos: nextFails })
          .eq('id', link.id);

        const lockedNow = nextFails >= MAX_PIN_ATTEMPTS;
        await admin.from('examenes_enlaces_auditoria').insert({
          id_enlace: link.id,
          id_examen: link.id_examen,
          evento: lockedNow ? 'bloqueado_pin' : 'pin_incorrecto',
          ip_hash: ipHash,
          user_agent: userAgent,
          detalle: `Intento fallido ${nextFails}/${MAX_PIN_ATTEMPTS}`,
        });

        return jsonResponse(
          {
            status: lockedNow ? 'pin_locked' : 'invalid_pin',
            ...baseMeta,
            intentos_restantes: Math.max(0, MAX_PIN_ATTEMPTS - nextFails),
            error: lockedNow
              ? 'Enlace bloqueado por demasiados intentos incorrectos de PIN.'
              : 'PIN incorrecto. Verifica el código e intenta de nuevo.',
          },
          403,
        );
      }
    }

    // Consumo atómico de apertura
    const { data: consumedRows, error: consumeErr } = await admin.rpc(
      'consume_shared_exam_open',
      { p_link_id: link.id },
    );

    const consumed = Array.isArray(consumedRows) ? consumedRows[0] : consumedRows;
    if (consumeErr || !consumed) {
      await admin.from('examenes_enlaces_auditoria').insert({
        id_enlace: link.id,
        id_examen: link.id_examen,
        evento: 'bloqueado_limite',
        ip_hash: ipHash,
        user_agent: userAgent,
        detalle: 'Límite de aperturas alcanzado o enlace inactivo',
      });
      return jsonResponse(
        { status: 'exhausted', ...baseMeta, error: 'Este enlace alcanzó su límite máximo de aperturas.' },
        403,
      );
    }

    // Generar Signed URL efímera (5 minutos)
    let signedUrl: string | null = null;
    if (exam?.archivo_url) {
      const storagePath = extractStoragePath(String(exam.archivo_url));
      const { data: signedData, error: signErr } = await admin.storage
        .from('examenes')
        .createSignedUrl(storagePath, EPHEMERAL_URL_TTL_SECONDS);

      if (!signErr && signedData?.signedUrl) {
        signedUrl = signedData.signedUrl;
      }
    }

    await admin.from('examenes_enlaces_auditoria').insert({
      id_enlace: link.id,
      id_examen: link.id_examen,
      evento: 'acceso_exitoso',
      ip_hash: ipHash,
      user_agent: userAgent,
      detalle: `Apertura ${consumed.aperturas_actuales}/${consumed.max_aperturas}`,
    });

    return jsonResponse({
      status: 'unlocked',
      ...baseMeta,
      aperturas_actuales: consumed.aperturas_actuales,
      max_aperturas: consumed.max_aperturas,
      signed_url: signedUrl,
      hallazgos: exam?.hallazgos ?? exam?.notas ?? null,
    });
  } catch (err) {
    console.error('access-shared-exam error:', err);
    return jsonResponse({ error: 'No se pudo procesar el acceso al examen.' }, 500);
  }
});
