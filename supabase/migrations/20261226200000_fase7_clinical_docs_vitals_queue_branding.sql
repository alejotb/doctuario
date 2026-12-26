-- ============================================================================
-- Fase 7: Identidad médica (firma, sello, logos, membrete, plantillas de
--         impresión por documento), fechas reales de consulta, documentos
--         clínicos emitidos, orden de llegada dinámico, estudios aplicados
--         en cita y seguimiento horario de signos vitales.
-- ============================================================================

-- 1. Columnas de identidad médica y plantillas de impresión en doctores
ALTER TABLE public.doctores
  ADD COLUMN IF NOT EXISTS firma_url text,
  ADD COLUMN IF NOT EXISTS sello_url text,
  ADD COLUMN IF NOT EXISTS logos_json jsonb NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS membrete_config jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS plantillas_impresion jsonb NOT NULL DEFAULT '{}'::jsonb;

-- 2. Columnas de fechas inmutables y documentos emitidos en historias_clinicas
ALTER TABLE public.historias_clinicas
  ADD COLUMN IF NOT EXISTS fecha_consulta timestamptz,
  ADD COLUMN IF NOT EXISTS fecha_finalizacion timestamptz,
  ADD COLUMN IF NOT EXISTS documentos_json jsonb NOT NULL DEFAULT '[]'::jsonb;

-- Backfill seguro de fecha_consulta para historias existentes (sin alterar fechas previas)
UPDATE public.historias_clinicas h
SET fecha_consulta = COALESCE(
  h.fecha_consulta,
  (SELECT c.fecha_hora FROM public.citas c WHERE c.id = h.id_cita LIMIT 1),
  h.created_at
)
WHERE h.fecha_consulta IS NULL;

UPDATE public.historias_clinicas
SET fecha_finalizacion = COALESCE(fecha_finalizacion, created_at)
WHERE fecha_finalizacion IS NULL;

CREATE INDEX IF NOT EXISTS idx_historias_clinicas_cita
  ON public.historias_clinicas (id_cita)
  WHERE id_cita IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_historias_clinicas_fecha
  ON public.historias_clinicas (id_paciente, fecha_consulta DESC);

-- 3. Columnas de borrador, orden de llegada dinámico y estudios aplicados en citas
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS es_borrador boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS borrador_consulta jsonb,
  ADD COLUMN IF NOT EXISTS orden_llegada integer,
  ADD COLUMN IF NOT EXISTS estudios_aplicados_json jsonb NOT NULL DEFAULT '[]'::jsonb;

CREATE INDEX IF NOT EXISTS idx_citas_doctor_llegada
  ON public.citas (id_doctor, llegada_confirmada, orden_llegada, hora_llegada);

-- 4. Tabla de seguimiento horario de signos vitales (append-only por toma)
CREATE TABLE IF NOT EXISTS public.signos_vitales_registro (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_paciente uuid NOT NULL,
  id_doctor uuid NOT NULL,
  id_cita uuid REFERENCES public.citas(id) ON DELETE SET NULL,
  registrado_por uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  fecha_registro timestamptz NOT NULL DEFAULT now(),
  pa text,
  fc text,
  fr text,
  temp text,
  spo2 text,
  peso text,
  talla text,
  imc text,
  glucemia text,
  medicamento_o_nota text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_signos_vitales_paciente_fecha
  ON public.signos_vitales_registro (id_paciente, fecha_registro DESC);

CREATE INDEX IF NOT EXISTS idx_signos_vitales_cita_fecha
  ON public.signos_vitales_registro (id_cita, fecha_registro ASC)
  WHERE id_cita IS NOT NULL;

ALTER TABLE public.signos_vitales_registro ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.signos_vitales_registro TO authenticated;

DROP POLICY IF EXISTS "signos_vitales_doctor_all" ON public.signos_vitales_registro;
CREATE POLICY "signos_vitales_doctor_all"
  ON public.signos_vitales_registro
  FOR ALL
  TO authenticated
  USING (id_doctor = auth.uid())
  WITH CHECK (id_doctor = auth.uid());

DROP POLICY IF EXISTS "signos_vitales_secretaria_select" ON public.signos_vitales_registro;
CREATE POLICY "signos_vitales_secretaria_select"
  ON public.signos_vitales_registro
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.secretaria_doctores sd
      WHERE sd.id_secretaria = auth.uid()
        AND sd.id_doctor = signos_vitales_registro.id_doctor
        AND sd.activo = true
    )
  );

DROP POLICY IF EXISTS "signos_vitales_secretaria_insert" ON public.signos_vitales_registro;
CREATE POLICY "signos_vitales_secretaria_insert"
  ON public.signos_vitales_registro
  FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.secretaria_doctores sd
      WHERE sd.id_secretaria = auth.uid()
        AND sd.id_doctor = signos_vitales_registro.id_doctor
        AND sd.activo = true
    )
  );

DROP POLICY IF EXISTS "signos_vitales_paciente_select" ON public.signos_vitales_registro;
CREATE POLICY "signos_vitales_paciente_select"
  ON public.signos_vitales_registro
  FOR SELECT
  TO authenticated
  USING (
    id_paciente = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.pacientes p
      WHERE p.id = signos_vitales_registro.id_paciente
        AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
    )
  );

DROP POLICY IF EXISTS "signos_vitales_admin_select" ON public.signos_vitales_registro;
CREATE POLICY "signos_vitales_admin_select"
  ON public.signos_vitales_registro
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.usuarios u
      WHERE u.id = auth.uid()
        AND lower(coalesce(u.rol, '')) IN ('admin', 'administrador')
    )
  );
