// Supabase Edge Function: send-appointment-notification
// Conectar mediante Database Webhook en Supabase:
//   Tabla: public.notificaciones_citas | Evento: INSERT
// Secrets requeridos en Supabase (Project Settings -> Edge Functions -> Secrets):
//   - RESEND_API_KEY: clave API de https://resend.com (re_...)
//   - RESEND_FROM_EMAIL (opcional): ej. "Doctuario <notificaciones@doctuario.com>"
//   - WEBHOOK_SECRET (opcional): cabecera x-webhook-secret para autenticar el webhook

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

interface NotificacionRecord {
  id?: string;
  id_usuario?: string;
  id_cita?: string;
  tipo?: string;
  titulo?: string;
  mensaje?: string;
  minutos_retraso?: number;
  created_at?: string;
}

function escapeHtml(text: string): string {
  return text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const webhookSecret = Deno.env.get('WEBHOOK_SECRET');
  if (webhookSecret && req.headers.get('x-webhook-secret') !== webhookSecret) {
    return new Response(JSON.stringify({ error: 'Unauthorized' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const resendApiKey = Deno.env.get('RESEND_API_KEY');
  if (!resendApiKey) {
    return new Response(
      JSON.stringify({ skipped: true, reason: 'RESEND_API_KEY not configured' }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const fromEmail =
    Deno.env.get('RESEND_FROM_EMAIL') ?? 'Doctuario <notificaciones@doctuario.com>';
  const appBaseUrl = Deno.env.get('APP_BASE_URL') ?? 'https://doctuario.com';

  try {
    const body = await req.json();
    const record: NotificacionRecord = body?.record ?? body;

    if (!record?.id_usuario || !record?.titulo || !record?.mensaje) {
      return new Response(
        JSON.stringify({ skipped: true, reason: 'Incomplete notification payload' }),
        { status: 200, headers: { 'Content-Type': 'application/json' } },
      );
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false },
    });

    // 1. Resolver correo y nombre del destinatario
    let email = '';
    let nombre = 'Usuario';

    const { data: userRow } = await supabase
      .from('usuarios')
      .select('email, nombre')
      .eq('id', record.id_usuario)
      .maybeSingle();

    if (userRow?.email) email = String(userRow.email).trim();
    if (userRow?.nombre) nombre = String(userRow.nombre).trim();

    if (!email) {
      const { data: authData } = await supabase.auth.admin.getUserById(
        record.id_usuario,
      );
      if (authData?.user?.email) {
        email = authData.user.email.trim();
      }
    }

    if (!email || !email.includes('@')) {
      return new Response(
        JSON.stringify({ skipped: true, reason: 'Recipient has no email' }),
        { status: 200, headers: { 'Content-Type': 'application/json' } },
      );
    }

    const tituloSafe = escapeHtml(record.titulo);
    const mensajeSafe = escapeHtml(record.mensaje).replaceAll('\n', '<br/>');
    const nombreSafe = escapeHtml(nombre);

    const html = `
<!DOCTYPE html>
<html lang="es">
<head><meta charset="utf-8" /></head>
<body style="margin:0;padding:0;background-color:#f8fafc;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Arial,sans-serif;color:#0f172a;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="padding:24px 12px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:560px;background:#ffffff;border-radius:16px;border:1px solid #e2e8f0;overflow:hidden;">
          <tr>
            <td style="background:linear-gradient(135deg,#0284c7,#0f766e);padding:20px 24px;color:#ffffff;">
              <div style="font-size:19px;font-weight:700;letter-spacing:0.3px;">Doctuario</div>
              <div style="font-size:12px;opacity:0.9;margin-top:2px;">Notificación de tu consulta médica</div>
            </td>
          </tr>
          <tr>
            <td style="padding:24px;">
              <p style="margin:0 0 12px;font-size:14px;color:#475569;">Hola <strong>${nombreSafe}</strong>,</p>
              <h2 style="margin:0 0 12px;font-size:17px;color:#0f172a;">${tituloSafe}</h2>
              <div style="background:#f8fafc;border-left:4px solid #0284c7;border-radius:8px;padding:14px 16px;font-size:14px;line-height:1.55;color:#1e293b;">
                ${mensajeSafe}
              </div>
              <div style="margin-top:22px;text-align:center;">
                <a href="${escapeHtml(appBaseUrl)}" style="display:inline-block;background:#0284c7;color:#ffffff;text-decoration:none;font-weight:700;font-size:14px;padding:11px 22px;border-radius:10px;">
                  Abrir Doctuario
                </a>
              </div>
            </td>
          </tr>
          <tr>
            <td style="padding:14px 24px;background:#f8fafc;border-top:1px solid #e2e8f0;font-size:11px;color:#64748b;text-align:center;">
              Este es un correo transaccional automático de Doctuario. Por favor no respondas directamente a este mensaje.
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>`.trim();

    // 2. Enviar correo transaccional mediante Resend API
    const resendRes = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${resendApiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        from: fromEmail,
        to: [email],
        subject: record.titulo,
        html,
      }),
    });

    const resendBody = await resendRes.text();
    if (!resendRes.ok) {
      return new Response(
        JSON.stringify({ error: 'Resend API failed', status: resendRes.status, detail: resendBody }),
        { status: 502, headers: { 'Content-Type': 'application/json' } },
      );
    }

    return new Response(
      JSON.stringify({ sent: true, to: email, resend: resendBody }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { 'Content-Type': 'application/json' } },
    );
  }
});
