-- ==============================================================================
-- FASE 2: CORRECCIÓN DE DATOS CLÍNICOS, SIGNOS VITALES, ESTADOS Y RESERVA ATÓMICA
-- Tareas 2.1, 2.2, 2.3 y 2.6 del Plan Maestro de Auditoría Doctuario
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. TAREA 2.1: Separar estudios_configurados de doctores.clinicas_referencia
-- ------------------------------------------------------------------------------
ALTER TABLE public.doctores
  ADD COLUMN IF NOT EXISTS estudios_configurados JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS duracion_cita_minutos INT DEFAULT 30,
  ADD COLUMN IF NOT EXISTS limite_pacientes_dia INT DEFAULT 15,
  ADD COLUMN IF NOT EXISTS vacaciones_activo BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS vacaciones_inicio DATE,
  ADD COLUMN IF NOT EXISTS vacaciones_fin DATE;

ALTER TABLE public.pacientes
  ADD COLUMN IF NOT EXISTS nombre TEXT,
  ADD COLUMN IF NOT EXISTS email TEXT;

DO $$
DECLARE
  r RECORD;
  v_parsed JSONB;
BEGIN
  FOR r IN
    SELECT id, clinicas_referencia, estudios_configurados
    FROM public.doctores
    WHERE clinicas_referencia IS NOT NULL
      AND trim(clinicas_referencia) LIKE '[%]'
  LOOP
    BEGIN
      v_parsed := trim(r.clinicas_referencia)::jsonb;
      IF jsonb_typeof(v_parsed) = 'array' THEN
        IF r.estudios_configurados IS NULL
           OR r.estudios_configurados = '[]'::jsonb THEN
          UPDATE public.doctores
          SET estudios_configurados = v_parsed,
              clinicas_referencia = NULL
          WHERE id = r.id;
        ELSE
          UPDATE public.doctores
          SET clinicas_referencia = NULL
          WHERE id = r.id;
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      -- Si no es JSON válido pero empieza con '[', limpiar texto corrupto
      UPDATE public.doctores
      SET clinicas_referencia = NULL
      WHERE id = r.id;
    END;
  END LOOP;
END $$;

-- ------------------------------------------------------------------------------
-- 2. TAREA 2.2: Unificar estado canónico de citas cerradas ('completada')
-- ------------------------------------------------------------------------------
UPDATE public.citas
SET estado = 'completada'
WHERE lower(trim(coalesce(estado, ''))) = 'atendida';

-- ------------------------------------------------------------------------------
-- 3. TAREA 2.3: Columna dedicada signos_vitales (JSONB) en citas e historias
-- ------------------------------------------------------------------------------
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS signos_vitales JSONB;

ALTER TABLE public.historias_clinicas
  ADD COLUMN IF NOT EXISTS signos_vitales JSONB;

-- Migrar signos vitales legados que se guardaban como JSON dentro de citas.notas_medicas
DO $$
DECLARE
  r RECORD;
  v_json JSONB;
BEGIN
  FOR r IN
    SELECT id, notas_medicas, signos_vitales
    FROM public.citas
    WHERE notas_medicas IS NOT NULL
      AND trim(notas_medicas) LIKE '{%}'
  LOOP
    BEGIN
      v_json := trim(r.notas_medicas)::jsonb;
      IF jsonb_typeof(v_json) = 'object'
         AND (v_json ? 'pa' OR v_json ? 'fc' OR v_json ? 'temp' OR v_json ? 'spo2') THEN
        UPDATE public.citas
        SET signos_vitales = COALESCE(r.signos_vitales, v_json),
            notas_medicas = NULL
        WHERE id = r.id;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      -- Conservar notas_medicas intactas si no era JSON válido
      NULL;
    END;
  END LOOP;
END $$;

-- ------------------------------------------------------------------------------
-- 4. TAREA 2.6: RPC atómica reservar_cita_segura (previene doble reserva TOCTOU)
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.reservar_cita_segura(
  p_id_doctor UUID,
  p_id_paciente UUID,
  p_id_sede UUID,
  p_fecha_hora TIMESTAMPTZ,
  p_modalidad_atencion TEXT DEFAULT 'hora_fija',
  p_motivo TEXT DEFAULT 'Consulta Médica General',
  p_duracion_minutos INT DEFAULT NULL,
  p_trato_especial BOOLEAN DEFAULT FALSE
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

  -- Verificar autorización del solicitante
  IF NOT (
    public.es_admin()
    OR public.es_paciente_propio_o_representado(p_id_paciente)
    OR public.es_doctor_o_secretaria_activa(p_id_doctor)
  ) THEN
    RAISE EXCEPTION 'NO_AUTORIZADO: No tienes permisos para agendar una cita para este paciente.'
      USING ERRCODE = '42501';
  END IF;

  -- Respetar Modo Solo Lectura del médico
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

  -- Lock transaccional por (doctor, fecha) para eliminar condiciones de carrera TOCTOU
  PERFORM pg_advisory_xact_lock(
    hashtext('doctuario_cita|' || p_id_doctor::TEXT || '|' || v_fecha_local::TEXT)
  );

  -- Resolver duración real del doctor y validar vacaciones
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

  -- Garantizar fila del paciente antes de insertar cita (evita errores de FK)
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

  -- Validar disponibilidad según modalidad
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
    -- Validar solapamiento real de rangos de tiempo en hora fija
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
    now()
  );

  RETURN jsonb_build_object(
    'id', v_cita_id,
    'estado', 'por_confirmar',
    'fecha_hora', p_fecha_hora,
    'duracion_minutos', v_duracion,
    'sincronizado_doctor', true
  );
END;
$$;

REVOKE ALL ON FUNCTION public.reservar_cita_segura(UUID, UUID, UUID, TIMESTAMPTZ, TEXT, TEXT, INT, BOOLEAN) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.reservar_cita_segura(UUID, UUID, UUID, TIMESTAMPTZ, TEXT, TEXT, INT, BOOLEAN) TO authenticated;
