-- ============================================================================
-- Fase 6: Identificadores normalizados (Login por Cédula/Teléfono),
--         flag de menores sin cédula y Sistema Seguro de Enlaces Compartidos
--         de Exámenes Médicos (PIN opcional, límite de aperturas, revocación
--         instantánea y bitácora de auditoría).
-- ============================================================================

-- 1. Columna explícita para menores de edad sin cédula
ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS es_menor_sin_cedula boolean NOT NULL DEFAULT false;

ALTER TABLE public.pacientes
  ADD COLUMN IF NOT EXISTS es_menor_sin_cedula boolean NOT NULL DEFAULT false;

-- 2. Funciones auxiliares inmutables para normalizar cédulas y teléfonos
CREATE OR REPLACE FUNCTION public.normalize_cedula_key(raw_val text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT regexp_replace(upper(coalesce(raw_val, '')), '[^0-9]', '', 'g');
$$;

CREATE OR REPLACE FUNCTION public.normalize_phone_key(raw_val text)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  digits text;
BEGIN
  digits := regexp_replace(coalesce(raw_val, ''), '[^0-9]', '', 'g');
  -- Normalizar prefijo internacional Venezuela (+58 / 58) o cero inicial (0414...)
  IF length(digits) > 10 AND left(digits, 2) = '58' THEN
    digits := substr(digits, 3);
  END IF;
  IF length(digits) = 11 AND left(digits, 1) = '0' THEN
    digits := substr(digits, 2);
  END IF;
  RETURN digits;
END;
$$;

CREATE INDEX IF NOT EXISTS idx_usuarios_cedula_norm
  ON public.usuarios (public.normalize_cedula_key(cedula))
  WHERE cedula IS NOT NULL AND length(trim(cedula)) > 0;

CREATE INDEX IF NOT EXISTS idx_usuarios_telefono_norm
  ON public.usuarios (public.normalize_phone_key(telefono))
  WHERE telefono IS NOT NULL AND length(trim(telefono)) > 0;

-- 3. Tabla de enlaces compartidos seguros para exámenes médicos
CREATE TABLE IF NOT EXISTS public.examenes_enlaces_compartidos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_examen uuid NOT NULL REFERENCES public.examenes_medicos(id) ON DELETE CASCADE,
  id_paciente uuid NOT NULL,
  creado_por uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  token text NOT NULL UNIQUE,
  pin_hash text,
  pin_salt text,
  max_aperturas integer NOT NULL DEFAULT 3 CHECK (max_aperturas >= 1 AND max_aperturas <= 50),
  aperturas_actuales integer NOT NULL DEFAULT 0 CHECK (aperturas_actuales >= 0),
  intentos_pin_fallidos integer NOT NULL DEFAULT 0 CHECK (intentos_pin_fallidos >= 0),
  expira_en timestamptz NOT NULL,
  revocado boolean NOT NULL DEFAULT false,
  revocado_en timestamptz,
  revocado_por uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  etiqueta_destinatario text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_examenes_enlaces_examen
  ON public.examenes_enlaces_compartidos (id_examen, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_examenes_enlaces_token
  ON public.examenes_enlaces_compartidos (token);

-- 4. Tabla de auditoría de enlaces compartidos
CREATE TABLE IF NOT EXISTS public.examenes_enlaces_auditoria (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_enlace uuid NOT NULL REFERENCES public.examenes_enlaces_compartidos(id) ON DELETE CASCADE,
  id_examen uuid NOT NULL REFERENCES public.examenes_medicos(id) ON DELETE CASCADE,
  evento text NOT NULL CHECK (
    evento IN (
      'creado',
      'acceso_exitoso',
      'pin_incorrecto',
      'bloqueado_pin',
      'bloqueado_limite',
      'expirado',
      'revocado',
      'revocado_manual'
    )
  ),
  ip_hash text,
  user_agent text,
  detalle text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_examenes_auditoria_enlace
  ON public.examenes_enlaces_auditoria (id_enlace, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_examenes_auditoria_examen
  ON public.examenes_enlaces_auditoria (id_examen, created_at DESC);

-- 5. Función auxiliar de autorización para enlaces de un examen
CREATE OR REPLACE FUNCTION public.can_manage_exam_share(p_id_examen uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.examenes_medicos e
    WHERE e.id = p_id_examen
      AND (
        e.id_paciente = auth.uid()
        OR e.id_doctor = auth.uid()
        OR e.subido_por_usuario_id = auth.uid()
        OR EXISTS (
          SELECT 1
          FROM public.pacientes p
          WHERE p.id = e.id_paciente
            AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
        )
        OR EXISTS (
          SELECT 1
          FROM public.secretaria_doctores sd
          WHERE sd.id_secretaria = auth.uid()
            AND sd.id_doctor = e.id_doctor
            AND sd.activo = true
        )
        OR EXISTS (
          SELECT 1
          FROM public.usuarios u
          WHERE u.id = auth.uid()
            AND lower(coalesce(u.rol, '')) IN ('admin', 'administrador')
        )
      )
  );
$$;

REVOKE ALL ON FUNCTION public.can_manage_exam_share(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.can_manage_exam_share(uuid) TO authenticated;

-- 5b. Resolución exacta por cédula o teléfono normalizado (solo para Edge Function service_role)
CREATE OR REPLACE FUNCTION public.resolve_login_identifier(
  p_cedula_digits text,
  p_phone_digits text
)
RETURNS TABLE (
  id uuid,
  email text,
  cedula text,
  telefono text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT u.id, u.email, u.cedula, u.telefono
  FROM public.usuarios u
  WHERE (
      length(coalesce(p_cedula_digits, '')) >= 5
      AND public.normalize_cedula_key(u.cedula) = p_cedula_digits
    )
    OR (
      length(coalesce(p_phone_digits, '')) >= 9
      AND public.normalize_phone_key(u.telefono) = p_phone_digits
    )
  LIMIT 5;
$$;

REVOKE ALL ON FUNCTION public.resolve_login_identifier(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.resolve_login_identifier(text, text) TO service_role;

-- 6. Función atómica para consumir una apertura válida (usada por Edge Function service_role)
CREATE OR REPLACE FUNCTION public.consume_shared_exam_open(p_link_id uuid)
RETURNS TABLE (
  id uuid,
  aperturas_actuales integer,
  max_aperturas integer,
  expira_en timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  UPDATE public.examenes_enlaces_compartidos l
  SET aperturas_actuales = l.aperturas_actuales + 1
  WHERE l.id = p_link_id
    AND l.revocado = false
    AND l.expira_en > now()
    AND l.aperturas_actuales < l.max_aperturas
    AND l.intentos_pin_fallidos < 5
  RETURNING l.id, l.aperturas_actuales, l.max_aperturas, l.expira_en;
END;
$$;

REVOKE ALL ON FUNCTION public.consume_shared_exam_open(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.consume_shared_exam_open(uuid) TO service_role;

-- 7. Row Level Security estricta (cero acceso anónimo directo)
ALTER TABLE public.examenes_enlaces_compartidos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.examenes_enlaces_auditoria ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "exam_links_select_authorized" ON public.examenes_enlaces_compartidos;
CREATE POLICY "exam_links_select_authorized"
  ON public.examenes_enlaces_compartidos
  FOR SELECT
  TO authenticated
  USING (
    creado_por = auth.uid()
    OR id_paciente = auth.uid()
    OR public.can_manage_exam_share(id_examen)
  );

DROP POLICY IF EXISTS "exam_links_insert_authorized" ON public.examenes_enlaces_compartidos;
CREATE POLICY "exam_links_insert_authorized"
  ON public.examenes_enlaces_compartidos
  FOR INSERT
  TO authenticated
  WITH CHECK (
    creado_por = auth.uid()
    AND public.can_manage_exam_share(id_examen)
  );

DROP POLICY IF EXISTS "exam_links_update_revoke_authorized" ON public.examenes_enlaces_compartidos;
CREATE POLICY "exam_links_update_revoke_authorized"
  ON public.examenes_enlaces_compartidos
  FOR UPDATE
  TO authenticated
  USING (
    creado_por = auth.uid()
    OR id_paciente = auth.uid()
    OR public.can_manage_exam_share(id_examen)
  )
  WITH CHECK (
    creado_por = auth.uid()
    OR id_paciente = auth.uid()
    OR public.can_manage_exam_share(id_examen)
  );

DROP POLICY IF EXISTS "exam_audit_select_authorized" ON public.examenes_enlaces_auditoria;
CREATE POLICY "exam_audit_select_authorized"
  ON public.examenes_enlaces_auditoria
  FOR SELECT
  TO authenticated
  USING (public.can_manage_exam_share(id_examen));

DROP POLICY IF EXISTS "exam_audit_insert_authorized" ON public.examenes_enlaces_auditoria;
CREATE POLICY "exam_audit_insert_authorized"
  ON public.examenes_enlaces_auditoria
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.can_manage_exam_share(id_examen)
    AND evento IN ('creado', 'revocado_manual')
  );
