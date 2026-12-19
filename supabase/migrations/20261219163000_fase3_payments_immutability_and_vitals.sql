-- ==============================================================================
-- FASE 3: COMPROBANTES DE PAGO, INMUTABILIDAD CLÍNICA (ADDENDUM),
-- ANTECEDENTES/ALERGIAS Y REALTIME EN NOTIFICACIONES
-- Tareas 3.2, 3.3 y 3.4 del Plan Maestro de Auditoría Doctuario
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Columnas clínicas en pacientes, métodos de pago en doctores y recibos en citas
-- ------------------------------------------------------------------------------
ALTER TABLE public.pacientes
  ADD COLUMN IF NOT EXISTS alergias TEXT,
  ADD COLUMN IF NOT EXISTS antecedentes TEXT,
  ADD COLUMN IF NOT EXISTS tipo_sangre TEXT;

ALTER TABLE public.doctores
  ADD COLUMN IF NOT EXISTS datos_pago JSONB;

ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS comprobante_pago_url TEXT,
  ADD COLUMN IF NOT EXISTS referencia_pago TEXT,
  ADD COLUMN IF NOT EXISTS metodo_pago TEXT,
  ADD COLUMN IF NOT EXISTS estado_pago_cita TEXT DEFAULT 'pendiente',
  ADD COLUMN IF NOT EXISTS pago_verificado_por UUID,
  ADD COLUMN IF NOT EXISTS pago_verificado_at TIMESTAMPTZ;

ALTER TABLE public.historias_clinicas
  ADD COLUMN IF NOT EXISTS notas_privadas TEXT,
  ADD COLUMN IF NOT EXISTS datos_historia_json JSONB,
  ADD COLUMN IF NOT EXISTS signos_vitales JSONB,
  ADD COLUMN IF NOT EXISTS addendums JSONB DEFAULT '[]'::jsonb;

-- ------------------------------------------------------------------------------
-- 2. Bucket privado comprobantes_pago y políticas RLS estrictas en Storage
-- ------------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit)
VALUES ('comprobantes_pago', 'comprobantes_pago', false, 5242880)
ON CONFLICT (id) DO UPDATE SET public = false, file_size_limit = 5242880;

DROP POLICY IF EXISTS "Lectura segura de comprobantes de pago" ON storage.objects;
DROP POLICY IF EXISTS "Subida segura de comprobantes de pago" ON storage.objects;
DROP POLICY IF EXISTS "Eliminacion segura de comprobantes de pago" ON storage.objects;

CREATE POLICY "Lectura segura de comprobantes de pago"
ON storage.objects FOR SELECT TO authenticated
USING (
  bucket_id = 'comprobantes_pago'
  AND (
    owner = auth.uid()
    OR public.es_admin()
    OR (
      (storage.foldername(name))[1] = 'pacientes'
      AND (storage.foldername(name))[2] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      AND (
        public.es_paciente_propio_o_representado(((storage.foldername(name))[2])::uuid)
        OR public.tiene_relacion_clinica_con_paciente(((storage.foldername(name))[2])::uuid)
      )
    )
    OR EXISTS (
      SELECT 1
      FROM public.citas c
      WHERE c.comprobante_pago_url = name
        AND (
          public.es_doctor_o_secretaria_activa(c.id_doctor)
          OR public.es_paciente_propio_o_representado(c.id_paciente)
        )
    )
  )
);

CREATE POLICY "Subida segura de comprobantes de pago"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'comprobantes_pago'
  AND (
    public.es_admin()
    OR public.es_doctor_aprobado()
    OR public.es_secretaria_activa()
    OR (
      (storage.foldername(name))[1] = 'pacientes'
      AND (storage.foldername(name))[2] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      AND public.es_paciente_propio_o_representado(((storage.foldername(name))[2])::uuid)
    )
  )
);

CREATE POLICY "Eliminacion segura de comprobantes de pago"
ON storage.objects FOR DELETE TO authenticated
USING (
  bucket_id = 'comprobantes_pago'
  AND (owner = auth.uid() OR public.es_admin())
);

-- ------------------------------------------------------------------------------
-- 3. Actualizar RPC atómica reservar_cita_segura para aceptar comprobante de pago
-- ------------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.reservar_cita_segura(UUID, UUID, UUID, TIMESTAMPTZ, TEXT, TEXT, INT, BOOLEAN);
DROP FUNCTION IF EXISTS public.reservar_cita_segura(UUID, UUID, UUID, TIMESTAMPTZ, TEXT, TEXT, INT, BOOLEAN, TEXT, TEXT, TEXT);

CREATE OR REPLACE FUNCTION public.reservar_cita_segura(
  p_id_doctor UUID,
  p_id_paciente UUID,
  p_id_sede UUID,
  p_fecha_hora TIMESTAMPTZ,
  p_modalidad_atencion TEXT DEFAULT 'hora_fija',
  p_motivo TEXT DEFAULT 'Consulta Médica General',
  p_duracion_minutos INT DEFAULT NULL,
  p_trato_especial BOOLEAN DEFAULT FALSE,
  p_comprobante_pago_url TEXT DEFAULT NULL,
  p_referencia_pago TEXT DEFAULT NULL,
  p_metodo_pago TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_duracion INT;
  v_modalidad TEXT;
  v_fecha_local DATE;
  v_dia_semana INT;
  v_bloqueado BOOLEAN := FALSE;
  v_hay_colision BOOLEAN := FALSE;
  v_citas_dia INT := 0;
  v_cupo_max INT := 15;
  v_cita_id UUID := gen_random_uuid();
  v_motivo TEXT;
  v_doc_vac_activo BOOLEAN := FALSE;
  v_doc_vac_inicio DATE;
  v_doc_vac_fin DATE;
  v_estado_pago TEXT := 'pendiente';
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'NO_AUTENTICADO: Debes iniciar sesión para solicitar una cita.'
      USING ERRCODE = '42501';
  END IF;

  IF p_id_doctor IS NULL OR p_id_paciente IS NULL OR p_fecha_hora IS NULL THEN
    RAISE EXCEPTION 'DATOS_INVALIDOS: Faltan datos obligatorios para agendar la cita.'
      USING ERRCODE = '22023';
  END IF;

  IF p_id_doctor = p_id_paciente AND NOT public.es_admin() THEN
    RAISE EXCEPTION 'AUTO_CITA: No puedes solicitar una cita médica contigo mismo.'
      USING ERRCODE = '22023';
  END IF;

  IF NOT (
    public.es_admin()
    OR public.es_paciente_propio_o_representado(p_id_paciente)
    OR public.es_doctor_o_secretaria_activa(p_id_doctor)
  ) THEN
    RAISE EXCEPTION 'NO_AUTORIZADO: No tienes permisos para agendar una cita para este paciente.'
      USING ERRCODE = '42501';
  END IF;

  IF NOT public.doctor_puede_escribir(p_id_doctor) THEN
    RAISE EXCEPTION 'SOLO_LECTURA: Este consultorio no acepta nuevas reservas temporalmente.'
      USING ERRCODE = '42501';
  END IF;

  v_fecha_local := (p_fecha_hora AT TIME ZONE 'America/Caracas')::DATE;
  v_dia_semana := EXTRACT(ISODOW FROM (p_fecha_hora AT TIME ZONE 'America/Caracas'))::INT;
  v_modalidad := lower(trim(coalesce(p_modalidad_atencion, 'hora_fija')));
  v_motivo := CASE
    WHEN p_motivo IS NOT NULL AND trim(p_motivo) <> '' THEN trim(p_motivo)
    ELSE 'Consulta Médica General'
  END;

  IF (p_comprobante_pago_url IS NOT NULL AND trim(p_comprobante_pago_url) <> '')
     OR (p_referencia_pago IS NOT NULL AND trim(p_referencia_pago) <> '') THEN
    v_estado_pago := 'por_verificar';
  END IF;

  PERFORM pg_advisory_xact_lock(
    hashtext('doctuario_cita|' || p_id_doctor::TEXT || '|' || v_fecha_local::TEXT)
  );

  SELECT
    greatest(10, least(240, coalesce(NULLIF(p_duracion_minutos, 0), d.duracion_cita_minutos, 30))),
    coalesce(d.limite_pacientes_dia, 15),
    coalesce(d.vacaciones_activo, false),
    d.vacaciones_inicio,
    d.vacaciones_fin
  INTO v_duracion, v_cupo_max, v_doc_vac_activo, v_doc_vac_inicio, v_doc_vac_fin
  FROM public.doctores d
  WHERE d.id = p_id_doctor;

  v_duracion := coalesce(v_duracion, greatest(10, least(240, coalesce(p_duracion_minutos, 30))));
  v_cupo_max := greatest(1, coalesce(v_cupo_max, 15));

  IF v_doc_vac_activo
     AND v_doc_vac_inicio IS NOT NULL
     AND v_doc_vac_fin IS NOT NULL
     AND v_fecha_local BETWEEN v_doc_vac_inicio AND v_doc_vac_fin THEN
    RAISE EXCEPTION 'DOCTOR_BLOQUEADO: El especialista no tiene agenda disponible en la fecha seleccionada.'
      USING ERRCODE = 'P0001';
  END IF;

  IF to_regclass('public.doctor_bloqueos') IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1
      FROM public.doctor_bloqueos b
      WHERE b.id_doctor = p_id_doctor
        AND b.fecha::DATE = v_fecha_local
    ) INTO v_bloqueado;

    IF v_bloqueado THEN
      RAISE EXCEPTION 'DOCTOR_BLOQUEADO: La fecha seleccionada se encuentra bloqueada en la agenda del especialista.'
        USING ERRCODE = 'P0001';
    END IF;
  END IF;

  INSERT INTO public.pacientes (id, id_usuario, nombre, telefono, cedula, email, created_at)
  SELECT
    p_id_paciente,
    p_id_paciente,
    u.nombre,
    u.telefono,
    u.cedula,
    u.email,
    now()
  FROM public.usuarios u
  WHERE u.id = p_id_paciente
  ON CONFLICT (id) DO NOTHING;

  IF v_modalidad = 'orden_llegada' THEN
    IF to_regclass('public.horarios_disponibilidad') IS NOT NULL THEN
      SELECT coalesce(MAX(h.cupo_maximo), v_cupo_max)
      INTO v_cupo_max
      FROM public.horarios_disponibilidad h
      WHERE h.id_doctor = p_id_doctor
        AND h.dia_semana = v_dia_semana
        AND coalesce(h.activo, true) = true
        AND (p_id_sede IS NULL OR h.id_sede IS NULL OR h.id_sede = p_id_sede);
    END IF;

    SELECT count(*)
    INTO v_citas_dia
    FROM public.citas c
    WHERE c.id_doctor = p_id_doctor
      AND lower(trim(coalesce(c.estado, ''))) NOT IN ('cancelada', 'rechazada')
      AND c.fecha_hora IS NOT NULL
      AND (c.fecha_hora AT TIME ZONE 'America/Caracas')::DATE = v_fecha_local;

    IF v_citas_dia >= v_cupo_max THEN
      RAISE EXCEPTION 'CUPO_AGOTADO: Se agotaron los cupos disponibles para este día. Por favor elige otra fecha.'
        USING ERRCODE = 'P0001';
    END IF;
  ELSE
    SELECT EXISTS (
      SELECT 1
      FROM public.citas c
      WHERE c.id_doctor = p_id_doctor
        AND lower(trim(coalesce(c.estado, ''))) NOT IN ('cancelada', 'rechazada')
        AND c.fecha_hora IS NOT NULL
        AND (
          c.fecha_hora,
          c.fecha_hora + make_interval(mins => greatest(coalesce(c.duracion_minutos, v_duracion), 5))
        ) OVERLAPS (
          p_fecha_hora,
          p_fecha_hora + make_interval(mins => v_duracion)
        )
    ) INTO v_hay_colision;

    IF v_hay_colision THEN
      RAISE EXCEPTION 'HORARIO_OCUPADO: El horario seleccionado ya no se encuentra disponible. Por favor elige otro horario libre.'
        USING ERRCODE = 'P0001';
    END IF;
  END IF;

  INSERT INTO public.citas (
    id,
    id_doctor,
    id_paciente,
    id_sede,
    fecha_hora,
    fecha_hora_estimada_actual,
    duracion_minutos,
    modalidad_atencion,
    estado,
    motivo,
    trato_especial,
    comprobante_pago_url,
    referencia_pago,
    metodo_pago,
    estado_pago_cita,
    created_at
  ) VALUES (
    v_cita_id,
    p_id_doctor,
    p_id_paciente,
    p_id_sede,
    p_fecha_hora,
    p_fecha_hora,
    v_duracion,
    v_modalidad,
    'por_confirmar',
    v_motivo,
    coalesce(p_trato_especial, false),
    NULLIF(trim(coalesce(p_comprobante_pago_url, '')), ''),
    NULLIF(trim(coalesce(p_referencia_pago, '')), ''),
    NULLIF(trim(coalesce(p_metodo_pago, '')), ''),
    v_estado_pago,
    now()
  );

  RETURN jsonb_build_object(
    'id', v_cita_id,
    'estado', 'por_confirmar',
    'estado_pago_cita', v_estado_pago,
    'fecha_hora', p_fecha_hora,
    'duracion_minutos', v_duracion,
    'sincronizado_doctor', true
  );
END;
$$;

REVOKE ALL ON FUNCTION public.reservar_cita_segura(UUID, UUID, UUID, TIMESTAMPTZ, TEXT, TEXT, INT, BOOLEAN, TEXT, TEXT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.reservar_cita_segura(UUID, UUID, UUID, TIMESTAMPTZ, TEXT, TEXT, INT, BOOLEAN, TEXT, TEXT, TEXT) TO authenticated;

-- ------------------------------------------------------------------------------
-- 4. TAREA 3.4: Inmutabilidad de historias_clinicas tras 24h (solo Addendum)
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.proteger_inmutabilidad_historia()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_old_add JSONB;
  v_new_add JSONB;
  v_old_len INT;
  v_i INT;
BEGIN
  IF current_user IN ('postgres', 'supabase_admin', 'supabase_auth_admin', 'service_role')
     OR public.es_admin() THEN
    RETURN COALESCE(NEW, OLD);
  END IF;

  -- Dentro de las primeras 24 horas se permite edición normal por el médico tratante
  IF OLD.created_at >= now() - INTERVAL '24 hours' THEN
    RETURN COALESCE(NEW, OLD);
  END IF;

  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'HISTORIA_INMUTABLE: Las evoluciones clínicas con más de 24 horas no pueden eliminarse. Agrega una Nota Aclaratoria (Addendum).'
      USING ERRCODE = '42501';
  END IF;

  -- TG_OP = 'UPDATE': bloquear cambios al contenido clínico original
  IF NEW.motivo_consulta IS DISTINCT FROM OLD.motivo_consulta
     OR NEW.sintomas IS DISTINCT FROM OLD.sintomas
     OR NEW.examen_fisico IS DISTINCT FROM OLD.examen_fisico
     OR NEW.diagnostico IS DISTINCT FROM OLD.diagnostico
     OR NEW.tratamiento IS DISTINCT FROM OLD.tratamiento
     OR NEW.notas_privadas IS DISTINCT FROM OLD.notas_privadas
     OR NEW.datos_historia_json IS DISTINCT FROM OLD.datos_historia_json
     OR NEW.signos_vitales IS DISTINCT FROM OLD.signos_vitales
     OR NEW.id_paciente IS DISTINCT FROM OLD.id_paciente
     OR NEW.id_doctor IS DISTINCT FROM OLD.id_doctor
     OR NEW.id_cita IS DISTINCT FROM OLD.id_cita THEN
    RAISE EXCEPTION 'HISTORIA_INMUTABLE: Las historias clínicas con más de 24 horas son inmutables. Utiliza "Agregar Nota Aclaratoria (Addendum)".'
      USING ERRCODE = '42501';
  END IF;

  -- Verificar que solo se anexen nuevos addendums sin borrar ni alterar los previos
  v_old_add := COALESCE(OLD.addendums, '[]'::jsonb);
  v_new_add := COALESCE(NEW.addendums, '[]'::jsonb);

  IF jsonb_typeof(v_new_add) <> 'array' THEN
    RAISE EXCEPTION 'ADDENDUM_INVALIDO: El formato de notas aclaratorias debe ser un arreglo JSON.'
      USING ERRCODE = '22023';
  END IF;

  v_old_len := jsonb_array_length(v_old_add);
  IF jsonb_array_length(v_new_add) < v_old_len THEN
    RAISE EXCEPTION 'HISTORIA_INMUTABLE: No se pueden eliminar notas aclaratorias previas.'
      USING ERRCODE = '42501';
  END IF;

  FOR v_i IN 0 .. (v_old_len - 1) LOOP
    IF (v_new_add -> v_i) IS DISTINCT FROM (v_old_add -> v_i) THEN
      RAISE EXCEPTION 'HISTORIA_INMUTABLE: No se pueden modificar notas aclaratorias previas.'
        USING ERRCODE = '42501';
    END IF;
  END LOOP;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_inmutabilidad_historia_clinica ON public.historias_clinicas;
CREATE TRIGGER trg_inmutabilidad_historia_clinica
  BEFORE UPDATE OR DELETE ON public.historias_clinicas
  FOR EACH ROW
  EXECUTE FUNCTION public.proteger_inmutabilidad_historia();

-- ------------------------------------------------------------------------------
-- 5. TAREA 3.3: Habilitar Realtime para public.notificaciones_citas
-- ------------------------------------------------------------------------------
DO $$
BEGIN
  IF to_regclass('public.notificaciones_citas') IS NOT NULL THEN
    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'notificaciones_citas'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.notificaciones_citas;
    END IF;
  END IF;
EXCEPTION WHEN OTHERS THEN
  NULL;
END $$;
