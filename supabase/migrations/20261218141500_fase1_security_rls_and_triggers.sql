-- ==============================================================================
-- FASE 1: SEGURIDAD CRÍTICA, BLINDAJE ANTI-ESCALADA DE PRIVILEGIOS Y RLS COMPLETO
-- Tareas 1.1, 1.2, 1.3 y 1.4 del Plan Maestro de Auditoría Doctuario
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. TAREA 1.1: Eliminar columnas de credenciales reversibles y claves de tenant
-- ------------------------------------------------------------------------------
ALTER TABLE IF EXISTS public.doctores_tenants
  DROP COLUMN IF EXISTS credencial_recuperacion_enc,
  DROP COLUMN IF EXISTS credencial_recuperacion,
  DROP COLUMN IF EXISTS db_anon_key;

-- Asegurar columnas necesarias para RLS de forma idempotente
DO $$
BEGIN
  IF to_regclass('public.pacientes') IS NOT NULL THEN
    ALTER TABLE public.pacientes
      ADD COLUMN IF NOT EXISTS id_usuario UUID,
      ADD COLUMN IF NOT EXISTS id_usuario_representante UUID,
      ADD COLUMN IF NOT EXISTS id_doctor UUID,
      ADD COLUMN IF NOT EXISTS cuenta_vinculada BOOLEAN DEFAULT FALSE,
      ADD COLUMN IF NOT EXISTS cedula TEXT,
      ADD COLUMN IF NOT EXISTS telefono TEXT;
  END IF;

  IF to_regclass('public.doctores_tenants') IS NOT NULL THEN
    ALTER TABLE public.doctores_tenants
      ADD COLUMN IF NOT EXISTS modo_solo_lectura BOOLEAN DEFAULT FALSE,
      ADD COLUMN IF NOT EXISTS estado_pago TEXT DEFAULT 'al_dia',
      ADD COLUMN IF NOT EXISTS activo BOOLEAN DEFAULT TRUE,
      ADD COLUMN IF NOT EXISTS id_doctor_administrador UUID;
  END IF;

  IF to_regclass('public.secretaria_doctores') IS NOT NULL THEN
    ALTER TABLE public.secretaria_doctores
      ADD COLUMN IF NOT EXISTS activo BOOLEAN DEFAULT FALSE,
      ADD COLUMN IF NOT EXISTS id_sede UUID;
  END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 2. FUNCIONES HELPER SECURITY DEFINER (evitan recursión RLS 42P17)
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.es_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND (
      EXISTS (
        SELECT 1
        FROM public.usuarios u
        WHERE u.id = auth.uid()
          AND lower(trim(coalesce(u.rol, ''))) IN ('admin', 'administrador')
      )
      OR lower(trim(coalesce(auth.jwt() -> 'app_metadata' ->> 'rol', ''))) IN ('admin', 'administrador')
    );
$$;

CREATE OR REPLACE FUNCTION public.es_doctor_aprobado()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.doctores d
      WHERE d.id = auth.uid()
        AND coalesce(d.esta_aprobado, false) = true
        AND lower(trim(coalesce(d.estado_verificacion, 'aprobado'))) NOT IN ('suspendido', 'rechazado')
    );
$$;

CREATE OR REPLACE FUNCTION public.es_doctor_registrado()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.doctores d
      WHERE d.id = auth.uid()
    );
$$;

CREATE OR REPLACE FUNCTION public.es_secretaria_activa()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.secretaria_doctores sd
      WHERE sd.id_secretaria = auth.uid()
        AND coalesce(sd.activo, false) = true
    );
$$;

CREATE OR REPLACE FUNCTION public.es_doctor_o_secretaria_activa(p_doctor_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND p_doctor_id IS NOT NULL
    AND (
      auth.uid() = p_doctor_id
      OR EXISTS (
        SELECT 1
        FROM public.secretaria_doctores sd
        WHERE sd.id_secretaria = auth.uid()
          AND sd.id_doctor = p_doctor_id
          AND coalesce(sd.activo, false) = true
      )
    );
$$;

CREATE OR REPLACE FUNCTION public.doctor_puede_escribir(p_doctor_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_solo_lectura BOOLEAN := FALSE;
BEGIN
  IF public.es_admin() THEN
    RETURN TRUE;
  END IF;

  IF p_doctor_id IS NULL THEN
    RETURN FALSE;
  END IF;

  IF to_regclass('public.doctores_tenants') IS NULL THEN
    RETURN TRUE;
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.doctores_tenants dt
    WHERE dt.id_doctor = p_doctor_id
      AND (
        coalesce(dt.modo_solo_lectura, false) = true
        OR lower(trim(coalesce(dt.estado_pago, 'al_dia'))) = 'solo_lectura'
      )
  ) INTO v_solo_lectura;

  RETURN NOT v_solo_lectura;
END;
$$;

CREATE OR REPLACE FUNCTION public.es_paciente_propio_o_representado(p_paciente_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND p_paciente_id IS NOT NULL
    AND (
      auth.uid() = p_paciente_id
      OR EXISTS (
        SELECT 1
        FROM public.pacientes p
        WHERE p.id = p_paciente_id
          AND (
            p.id_usuario = auth.uid()
            OR p.id_usuario_representante = auth.uid()
          )
      )
    );
$$;

CREATE OR REPLACE FUNCTION public.tiene_relacion_clinica_con_paciente(p_paciente_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND p_paciente_id IS NOT NULL
    AND (
      EXISTS (
        SELECT 1
        FROM public.pacientes p
        WHERE p.id = p_paciente_id
          AND public.es_doctor_o_secretaria_activa(p.id_doctor)
      )
      OR EXISTS (
        SELECT 1
        FROM public.citas c
        WHERE c.id_paciente = p_paciente_id
          AND public.es_doctor_o_secretaria_activa(c.id_doctor)
      )
      OR EXISTS (
        SELECT 1
        FROM public.historias_clinicas hc
        WHERE hc.id_paciente = p_paciente_id
          AND public.es_doctor_o_secretaria_activa(hc.id_doctor)
      )
      OR EXISTS (
        SELECT 1
        FROM public.examenes_medicos e
        WHERE e.id_paciente = p_paciente_id
          AND public.es_doctor_o_secretaria_activa(e.id_doctor)
      )
    );
$$;

CREATE OR REPLACE FUNCTION public.es_secretaria_vinculada_por_doctor(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND p_user_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.secretaria_doctores sd
      WHERE sd.id_doctor = auth.uid()
        AND sd.id_secretaria = p_user_id
    );
$$;

CREATE OR REPLACE FUNCTION public.puede_reclamar_paciente_sin_vincular(
  p_cedula TEXT,
  p_telefono TEXT,
  p_id_usuario UUID,
  p_cuenta_vinculada BOOLEAN
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_cedula TEXT;
  v_user_tel TEXT;
  v_pac_cedula TEXT;
  v_pac_tel TEXT;
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN FALSE;
  END IF;

  IF p_id_usuario IS NOT NULL OR coalesce(p_cuenta_vinculada, false) = true THEN
    RETURN FALSE;
  END IF;

  SELECT
    regexp_replace(upper(coalesce(u.cedula, '')), '[^A-Z0-9]', '', 'g'),
    regexp_replace(coalesce(u.telefono, ''), '[^0-9]', '', 'g')
  INTO v_user_cedula, v_user_tel
  FROM public.usuarios u
  WHERE u.id = auth.uid()
  LIMIT 1;

  v_pac_cedula := regexp_replace(upper(coalesce(p_cedula, '')), '[^A-Z0-9]', '', 'g');
  v_pac_tel := regexp_replace(coalesce(p_telefono, ''), '[^0-9]', '', 'g');

  IF length(v_user_cedula) >= 6 AND v_user_cedula = v_pac_cedula THEN
    RETURN TRUE;
  END IF;

  IF length(v_user_tel) >= 7 AND length(v_pac_tel) >= 7
     AND right(v_user_tel, 7) = right(v_pac_tel, 7) THEN
    RETURN TRUE;
  END IF;

  RETURN FALSE;
END;
$$;

-- ------------------------------------------------------------------------------
-- 3. TAREA 1.2: Triggers Anti-Escalada de Privilegios en usuarios y doctores
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.proteger_rol_usuario()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_old_rol TEXT;
  v_new_rol TEXT;
BEGIN
  -- Permitir migraciones internas, servicio y administradores reales
  IF current_user IN ('postgres', 'supabase_admin', 'supabase_auth_admin', 'service_role')
     OR public.es_admin() THEN
    RETURN NEW;
  END IF;

  v_new_rol := lower(trim(coalesce(NEW.rol, 'paciente')));

  IF TG_OP = 'INSERT' THEN
    IF v_new_rol NOT IN ('paciente', 'doctor', 'secretaria') THEN
      RAISE EXCEPTION 'No autorizado para asignar el rol "%".', NEW.rol
        USING ERRCODE = '42501';
    END IF;
    NEW.rol := v_new_rol;
    RETURN NEW;
  END IF;

  -- TG_OP = 'UPDATE'
  v_old_rol := lower(trim(coalesce(OLD.rol, 'paciente')));

  IF v_new_rol IS DISTINCT FROM v_old_rol THEN
    -- Nunca permitir autoelevación a administrador ni escapar de suspensión
    IF v_new_rol IN ('admin', 'administrador', 'superadmin') THEN
      RAISE EXCEPTION 'Escalada de privilegios bloqueada: solo un administrador puede asignar rol admin.'
        USING ERRCODE = '42501';
    END IF;

    IF v_old_rol = 'suspendido' THEN
      RAISE EXCEPTION 'No autorizado para reactivar una cuenta suspendida.'
        USING ERRCODE = '42501';
    END IF;

    IF OLD.id = auth.uid() THEN
      -- Flujo legítimo de registro médico (requiere aprobación en tabla doctores)
      IF v_old_rol = 'paciente' AND v_new_rol = 'doctor' THEN
        NEW.rol := 'doctor';
        RETURN NEW;
      END IF;
      -- Auto-curación de secretaria ya vinculada y activada por un doctor
      IF v_old_rol = 'paciente' AND v_new_rol = 'secretaria' AND public.es_secretaria_activa() THEN
        NEW.rol := 'secretaria';
        RETURN NEW;
      END IF;
      RAISE EXCEPTION 'No autorizado para cambiar tu propio rol de "%" a "%".', v_old_rol, v_new_rol
        USING ERRCODE = '42501';
    ELSE
      -- Un doctor aprobado puede promover a secretaria a un usuario ya vinculado en secretaria_doctores
      IF public.es_doctor_aprobado()
         AND v_old_rol = 'paciente'
         AND v_new_rol = 'secretaria'
         AND public.es_secretaria_vinculada_por_doctor(OLD.id) THEN
        NEW.rol := 'secretaria';
        RETURN NEW;
      END IF;
      RAISE EXCEPTION 'No autorizado para modificar el rol de otro usuario.'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_proteger_rol_usuario ON public.usuarios;
CREATE TRIGGER trg_proteger_rol_usuario
  BEFORE INSERT OR UPDATE ON public.usuarios
  FOR EACH ROW
  EXECUTE FUNCTION public.proteger_rol_usuario();

CREATE OR REPLACE FUNCTION public.proteger_aprobacion_doctor()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_old_verif TEXT;
  v_new_verif TEXT;
BEGIN
  IF current_user IN ('postgres', 'supabase_admin', 'supabase_auth_admin', 'service_role')
     OR public.es_admin() THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    -- Ningún médico puede auto-aprobarse al crear su registro
    NEW.esta_aprobado := FALSE;
    NEW.estado_verificacion := 'pendiente';
    RETURN NEW;
  END IF;

  -- TG_OP = 'UPDATE'
  IF NEW.esta_aprobado IS DISTINCT FROM OLD.esta_aprobado THEN
    RAISE EXCEPTION 'Solo un administrador puede modificar esta_aprobado.'
      USING ERRCODE = '42501';
  END IF;

  v_old_verif := lower(trim(coalesce(OLD.estado_verificacion, 'pendiente')));
  v_new_verif := lower(trim(coalesce(NEW.estado_verificacion, 'pendiente')));

  IF v_new_verif IS DISTINCT FROM v_old_verif THEN
    -- Permitir únicamente el envío de colegiatura cuando el admin la solicitó
    IF v_old_verif = 'solicitud_credenciales' AND v_new_verif = 'pendiente' THEN
      NEW.estado_verificacion := 'pendiente';
      RETURN NEW;
    END IF;
    RAISE EXCEPTION 'Solo un administrador puede cambiar estado_verificacion.'
      USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_proteger_aprobacion_doctor ON public.doctores;
CREATE TRIGGER trg_proteger_aprobacion_doctor
  BEFORE INSERT OR UPDATE ON public.doctores
  FOR EACH ROW
  EXECUTE FUNCTION public.proteger_aprobacion_doctor();

-- Trigger automático para notificar a administradores al abrir un ticket de soporte
-- sin necesidad de exponer filas de administradores en public.usuarios a otros roles
CREATE OR REPLACE FUNCTION public.notificar_admins_nuevo_ticket()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF to_regclass('public.notificaciones_citas') IS NULL THEN
    RETURN NEW;
  END IF;

  INSERT INTO public.notificaciones_citas (id_usuario, tipo, titulo, mensaje, leido, created_at)
  SELECT
    u.id,
    'soporte_ticket',
    '🎫 Nuevo Ticket de Soporte (' || upper(coalesce(NEW.prioridad, 'normal')) || ')',
    'Dr(a). ' || coalesce(NEW.doctor_nombre, 'Médico') || ': ' || coalesce(NEW.asunto, 'Sin asunto'),
    FALSE,
    now()
  FROM public.usuarios u
  WHERE lower(trim(coalesce(u.rol, ''))) IN ('admin', 'administrador');

  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF to_regclass('public.soporte_tickets') IS NOT NULL THEN
    DROP TRIGGER IF EXISTS trg_notificar_admins_nuevo_ticket ON public.soporte_tickets;
    CREATE TRIGGER trg_notificar_admins_nuevo_ticket
      AFTER INSERT ON public.soporte_tickets
      FOR EACH ROW
      EXECUTE FUNCTION public.notificar_admins_nuevo_ticket();
  END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 4. LIMPIEZA DINÁMICA DE POLÍTICAS PERMISIVAS LEGACY Y ACTIVACIÓN DE RLS
-- ------------------------------------------------------------------------------
DO $$
DECLARE
  v_tbl TEXT;
  v_pol RECORD;
  v_tables TEXT[] := ARRAY[
    'usuarios',
    'doctores',
    'pacientes',
    'doctores_tenants',
    'soporte_tickets',
    'triage_consultas',
    'notificaciones_citas',
    'centros_medicos',
    'doctor_bloqueos',
    'secretaria_doctores',
    'historias_clinicas',
    'examenes_medicos',
    'citas',
    'doctor_sedes',
    'horarios_disponibilidad',
    'plantillas_historia'
  ];
BEGIN
  FOREACH v_tbl IN ARRAY v_tables LOOP
    IF to_regclass('public.' || v_tbl) IS NOT NULL THEN
      EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', v_tbl);
      FOR v_pol IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = v_tbl
      LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', v_pol.policyname, v_tbl);
      END LOOP;
    END IF;
  END LOOP;
END $$;

-- ------------------------------------------------------------------------------
-- 5. TAREAS 1.3 y 1.4: POLÍTICAS RLS COMPLETAS Y ENFORCEMENT DE SOLO LECTURA
-- ------------------------------------------------------------------------------

-- === 5.1 public.usuarios ===
CREATE POLICY "usuarios_select_public_doctors"
ON public.usuarios FOR SELECT TO anon, authenticated
USING (lower(trim(coalesce(rol, ''))) = 'doctor');

CREATE POLICY "usuarios_select_authenticated"
ON public.usuarios FOR SELECT TO authenticated
USING (
  auth.uid() = id
  OR public.es_admin()
  OR (
    public.es_doctor_registrado()
    AND lower(trim(coalesce(rol, 'paciente'))) IN ('paciente', 'secretaria')
  )
  OR (
    public.es_secretaria_activa()
    AND lower(trim(coalesce(rol, 'paciente'))) = 'paciente'
  )
  OR EXISTS (
    SELECT 1
    FROM public.pacientes p
    WHERE p.id = usuarios.id
      AND p.id_usuario_representante = auth.uid()
  )
);

CREATE POLICY "usuarios_insert_authenticated"
ON public.usuarios FOR INSERT TO authenticated
WITH CHECK (
  auth.uid() = id
  OR public.es_admin()
  OR (
    lower(trim(coalesce(rol, 'paciente'))) = 'paciente'
    AND (
      public.es_doctor_aprobado()
      OR public.es_secretaria_activa()
      OR email IS NULL
    )
  )
);

CREATE POLICY "usuarios_update_authenticated"
ON public.usuarios FOR UPDATE TO authenticated
USING (
  auth.uid() = id
  OR public.es_admin()
  OR (
    public.es_doctor_aprobado()
    AND (
      public.tiene_relacion_clinica_con_paciente(id)
      OR public.es_secretaria_vinculada_por_doctor(id)
    )
  )
  OR (
    public.es_secretaria_activa()
    AND public.tiene_relacion_clinica_con_paciente(id)
  )
)
WITH CHECK (
  public.es_admin()
  OR auth.uid() = id
  OR lower(trim(coalesce(rol, 'paciente'))) IN ('paciente', 'secretaria')
);

CREATE POLICY "usuarios_delete_admin"
ON public.usuarios FOR DELETE TO authenticated
USING (public.es_admin());

-- === 5.2 public.doctores ===
CREATE POLICY "doctores_select_public"
ON public.doctores FOR SELECT TO anon, authenticated
USING (true);

CREATE POLICY "doctores_insert_self_or_admin"
ON public.doctores FOR INSERT TO authenticated
WITH CHECK (auth.uid() = id OR public.es_admin());

CREATE POLICY "doctores_update_self_or_admin"
ON public.doctores FOR UPDATE TO authenticated
USING (auth.uid() = id OR public.es_admin())
WITH CHECK (auth.uid() = id OR public.es_admin());

CREATE POLICY "doctores_delete_admin"
ON public.doctores FOR DELETE TO authenticated
USING (public.es_admin());

-- === 5.3 public.pacientes ===
CREATE POLICY "pacientes_select_authorized"
ON public.pacientes FOR SELECT TO authenticated
USING (
  auth.uid() = id
  OR auth.uid() = id_usuario
  OR auth.uid() = id_usuario_representante
  OR public.es_admin()
  OR public.tiene_relacion_clinica_con_paciente(id)
  OR (
    (public.es_doctor_aprobado() OR public.es_secretaria_activa())
    AND id_doctor IS NULL
  )
  OR public.puede_reclamar_paciente_sin_vincular(cedula, telefono, id_usuario, cuenta_vinculada)
);

CREATE POLICY "pacientes_insert_authorized"
ON public.pacientes FOR INSERT TO authenticated
WITH CHECK (
  auth.uid() = id
  OR auth.uid() = id_usuario
  OR auth.uid() = id_usuario_representante
  OR public.es_admin()
  OR (
    public.es_doctor_aprobado()
    AND (id_doctor IS NULL OR id_doctor = auth.uid())
    AND public.doctor_puede_escribir(coalesce(id_doctor, auth.uid()))
  )
  OR (
    public.es_secretaria_activa()
    AND (
      id_doctor IS NULL
      OR (
        public.es_doctor_o_secretaria_activa(id_doctor)
        AND public.doctor_puede_escribir(id_doctor)
      )
    )
  )
);

CREATE POLICY "pacientes_update_authorized"
ON public.pacientes FOR UPDATE TO authenticated
USING (
  auth.uid() = id
  OR auth.uid() = id_usuario
  OR auth.uid() = id_usuario_representante
  OR public.es_admin()
  OR public.puede_reclamar_paciente_sin_vincular(cedula, telefono, id_usuario, cuenta_vinculada)
  OR (
    (public.es_doctor_aprobado() OR public.es_secretaria_activa())
    AND public.tiene_relacion_clinica_con_paciente(id)
  )
)
WITH CHECK (
  public.es_admin()
  OR auth.uid() = id
  OR auth.uid() = id_usuario
  OR auth.uid() = id_usuario_representante
  OR (
    (public.es_doctor_aprobado() OR public.es_secretaria_activa())
    AND public.tiene_relacion_clinica_con_paciente(id)
  )
);

CREATE POLICY "pacientes_delete_admin_or_rep"
ON public.pacientes FOR DELETE TO authenticated
USING (
  public.es_admin()
  OR auth.uid() = id_usuario_representante
);

-- === 5.4 public.secretaria_doctores ===
-- Bloquea auto-activación de secretarias (activo=true solo por el doctor o admin)
CREATE POLICY "secretaria_doctores_select"
ON public.secretaria_doctores FOR SELECT TO authenticated
USING (
  auth.uid() = id_doctor
  OR auth.uid() = id_secretaria
  OR public.es_admin()
);

CREATE POLICY "secretaria_doctores_insert"
ON public.secretaria_doctores FOR INSERT TO authenticated
WITH CHECK (
  public.es_admin()
  OR (
    auth.uid() = id_doctor
    AND public.es_doctor_aprobado()
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR (
    auth.uid() = id_secretaria
    AND coalesce(activo, false) = false
  )
);

CREATE POLICY "secretaria_doctores_update"
ON public.secretaria_doctores FOR UPDATE TO authenticated
USING (
  public.es_admin()
  OR (
    auth.uid() = id_doctor
    AND public.es_doctor_aprobado()
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR (
    auth.uid() = id_secretaria
    AND coalesce(activo, false) = false
  )
)
WITH CHECK (
  public.es_admin()
  OR (
    auth.uid() = id_doctor
    AND public.es_doctor_aprobado()
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR (
    auth.uid() = id_secretaria
    AND coalesce(activo, false) = false
  )
);

CREATE POLICY "secretaria_doctores_delete"
ON public.secretaria_doctores FOR DELETE TO authenticated
USING (
  auth.uid() = id_doctor
  OR auth.uid() = id_secretaria
  OR public.es_admin()
);

-- === 5.5 public.historias_clinicas ===
CREATE POLICY "historias_select_authorized"
ON public.historias_clinicas FOR SELECT TO authenticated
USING (
  public.es_admin()
  OR public.es_doctor_o_secretaria_activa(id_doctor)
  OR public.es_paciente_propio_o_representado(id_paciente)
);

CREATE POLICY "historias_insert_doctor_writable"
ON public.historias_clinicas FOR INSERT TO authenticated
WITH CHECK (
  public.es_admin()
  OR (
    auth.uid() = id_doctor
    AND public.es_doctor_aprobado()
    AND public.doctor_puede_escribir(id_doctor)
  )
);

CREATE POLICY "historias_update_doctor_writable"
ON public.historias_clinicas FOR UPDATE TO authenticated
USING (
  public.es_admin()
  OR (
    auth.uid() = id_doctor
    AND public.es_doctor_aprobado()
    AND public.doctor_puede_escribir(id_doctor)
  )
)
WITH CHECK (
  public.es_admin()
  OR (
    auth.uid() = id_doctor
    AND public.es_doctor_aprobado()
    AND public.doctor_puede_escribir(id_doctor)
  )
);

CREATE POLICY "historias_delete_doctor_writable"
ON public.historias_clinicas FOR DELETE TO authenticated
USING (
  public.es_admin()
  OR (
    auth.uid() = id_doctor
    AND public.es_doctor_aprobado()
    AND public.doctor_puede_escribir(id_doctor)
  )
);

-- === 5.6 public.examenes_medicos ===
CREATE POLICY "examenes_select_authorized"
ON public.examenes_medicos FOR SELECT TO authenticated
USING (
  public.es_admin()
  OR public.es_doctor_o_secretaria_activa(id_doctor)
  OR public.es_paciente_propio_o_representado(id_paciente)
);

CREATE POLICY "examenes_insert_authorized"
ON public.examenes_medicos FOR INSERT TO authenticated
WITH CHECK (
  public.es_admin()
  OR (
    public.es_doctor_o_secretaria_activa(id_doctor)
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR public.es_paciente_propio_o_representado(id_paciente)
);

CREATE POLICY "examenes_update_authorized"
ON public.examenes_medicos FOR UPDATE TO authenticated
USING (
  public.es_admin()
  OR (
    public.es_doctor_o_secretaria_activa(id_doctor)
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR public.es_paciente_propio_o_representado(id_paciente)
)
WITH CHECK (
  public.es_admin()
  OR (
    public.es_doctor_o_secretaria_activa(id_doctor)
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR public.es_paciente_propio_o_representado(id_paciente)
);

CREATE POLICY "examenes_delete_authorized"
ON public.examenes_medicos FOR DELETE TO authenticated
USING (
  public.es_admin()
  OR (
    auth.uid() = id_doctor
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR (
    subido_por_usuario_id = auth.uid()
    AND public.es_paciente_propio_o_representado(id_paciente)
  )
);

-- === 5.7 public.citas ===
CREATE POLICY "citas_select_authorized"
ON public.citas FOR SELECT TO authenticated
USING (
  public.es_admin()
  OR public.es_doctor_o_secretaria_activa(id_doctor)
  OR public.es_paciente_propio_o_representado(id_paciente)
);

CREATE POLICY "citas_insert_authorized"
ON public.citas FOR INSERT TO authenticated
WITH CHECK (
  public.es_admin()
  OR (
    public.es_doctor_o_secretaria_activa(id_doctor)
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR (
    public.es_paciente_propio_o_representado(id_paciente)
    AND public.doctor_puede_escribir(id_doctor)
  )
);

CREATE POLICY "citas_update_authorized"
ON public.citas FOR UPDATE TO authenticated
USING (
  public.es_admin()
  OR (
    public.es_doctor_o_secretaria_activa(id_doctor)
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR public.es_paciente_propio_o_representado(id_paciente)
)
WITH CHECK (
  public.es_admin()
  OR (
    public.es_doctor_o_secretaria_activa(id_doctor)
    AND public.doctor_puede_escribir(id_doctor)
  )
  OR public.es_paciente_propio_o_representado(id_paciente)
);

CREATE POLICY "citas_delete_doctor_or_admin"
ON public.citas FOR DELETE TO authenticated
USING (
  public.es_admin()
  OR (
    auth.uid() = id_doctor
    AND public.doctor_puede_escribir(id_doctor)
  )
);

-- === 5.8 public.doctor_sedes, horarios_disponibilidad, plantillas_historia ===
DO $$
BEGIN
  IF to_regclass('public.doctor_sedes') IS NOT NULL THEN
    CREATE POLICY "doctor_sedes_select_public"
    ON public.doctor_sedes FOR SELECT TO anon, authenticated
    USING (true);

    CREATE POLICY "doctor_sedes_write_owner_or_admin"
    ON public.doctor_sedes FOR ALL TO authenticated
    USING (
      public.es_admin()
      OR (auth.uid() = id_doctor AND public.doctor_puede_escribir(id_doctor))
    )
    WITH CHECK (
      public.es_admin()
      OR (auth.uid() = id_doctor AND public.doctor_puede_escribir(id_doctor))
    );
  END IF;

  IF to_regclass('public.horarios_disponibilidad') IS NOT NULL THEN
    CREATE POLICY "horarios_select_public"
    ON public.horarios_disponibilidad FOR SELECT TO anon, authenticated
    USING (true);

    CREATE POLICY "horarios_write_owner_or_admin"
    ON public.horarios_disponibilidad FOR ALL TO authenticated
    USING (
      public.es_admin()
      OR (auth.uid() = id_doctor AND public.doctor_puede_escribir(id_doctor))
    )
    WITH CHECK (
      public.es_admin()
      OR (auth.uid() = id_doctor AND public.doctor_puede_escribir(id_doctor))
    );
  END IF;

  IF to_regclass('public.plantillas_historia') IS NOT NULL THEN
    CREATE POLICY "plantillas_select_owner_or_admin"
    ON public.plantillas_historia FOR SELECT TO authenticated
    USING (auth.uid() = id_doctor OR public.es_admin());

    CREATE POLICY "plantillas_write_owner_or_admin"
    ON public.plantillas_historia FOR ALL TO authenticated
    USING (
      public.es_admin()
      OR (auth.uid() = id_doctor AND public.doctor_puede_escribir(id_doctor))
    )
    WITH CHECK (
      public.es_admin()
      OR (auth.uid() = id_doctor AND public.doctor_puede_escribir(id_doctor))
    );
  END IF;
END $$;

-- === 5.9 Tablas adicionales protegidas con verificación de existencia ===
DO $$
BEGIN
  -- doctores_tenants
  IF to_regclass('public.doctores_tenants') IS NOT NULL THEN
    CREATE POLICY "doctores_tenants_select_authorized"
    ON public.doctores_tenants FOR SELECT TO authenticated
    USING (
      public.es_admin()
      OR auth.uid() = id_doctor
      OR auth.uid() = id_doctor_administrador
      OR public.es_doctor_o_secretaria_activa(id_doctor)
    );

    CREATE POLICY "doctores_tenants_write_admin_only"
    ON public.doctores_tenants FOR ALL TO authenticated
    USING (public.es_admin())
    WITH CHECK (public.es_admin());
  END IF;

  -- soporte_tickets
  IF to_regclass('public.soporte_tickets') IS NOT NULL THEN
    CREATE POLICY "soporte_tickets_select_owner_or_admin"
    ON public.soporte_tickets FOR SELECT TO authenticated
    USING (auth.uid() = id_doctor OR public.es_admin());

    CREATE POLICY "soporte_tickets_insert_doctor_or_admin"
    ON public.soporte_tickets FOR INSERT TO authenticated
    WITH CHECK (
      public.es_admin()
      OR (auth.uid() = id_doctor AND public.es_doctor_registrado())
    );

    CREATE POLICY "soporte_tickets_update_admin_only"
    ON public.soporte_tickets FOR UPDATE TO authenticated
    USING (public.es_admin())
    WITH CHECK (public.es_admin());

    CREATE POLICY "soporte_tickets_delete_admin_only"
    ON public.soporte_tickets FOR DELETE TO authenticated
    USING (public.es_admin());
  END IF;

  -- triage_consultas
  IF to_regclass('public.triage_consultas') IS NOT NULL THEN
    CREATE POLICY "triage_select_authorized"
    ON public.triage_consultas FOR SELECT TO authenticated
    USING (
      public.es_admin()
      OR public.es_paciente_propio_o_representado(id_paciente)
      OR public.tiene_relacion_clinica_con_paciente(id_paciente)
      OR (
        id_cita IS NOT NULL
        AND EXISTS (
          SELECT 1
          FROM public.citas c
          WHERE c.id = triage_consultas.id_cita
            AND public.es_doctor_o_secretaria_activa(c.id_doctor)
        )
      )
    );

    CREATE POLICY "triage_insert_patient_or_admin"
    ON public.triage_consultas FOR INSERT TO authenticated
    WITH CHECK (
      public.es_admin()
      OR public.es_paciente_propio_o_representado(id_paciente)
    );

    CREATE POLICY "triage_update_patient_or_admin"
    ON public.triage_consultas FOR UPDATE TO authenticated
    USING (
      public.es_admin()
      OR public.es_paciente_propio_o_representado(id_paciente)
    )
    WITH CHECK (
      public.es_admin()
      OR public.es_paciente_propio_o_representado(id_paciente)
    );

    CREATE POLICY "triage_delete_admin_only"
    ON public.triage_consultas FOR DELETE TO authenticated
    USING (public.es_admin());
  END IF;

  -- notificaciones_citas
  IF to_regclass('public.notificaciones_citas') IS NOT NULL THEN
    CREATE POLICY "notificaciones_select_own_or_admin"
    ON public.notificaciones_citas FOR SELECT TO authenticated
    USING (auth.uid() = id_usuario OR public.es_admin());

    CREATE POLICY "notificaciones_update_own_or_admin"
    ON public.notificaciones_citas FOR UPDATE TO authenticated
    USING (auth.uid() = id_usuario OR public.es_admin())
    WITH CHECK (auth.uid() = id_usuario OR public.es_admin());

    CREATE POLICY "notificaciones_delete_own_or_admin"
    ON public.notificaciones_citas FOR DELETE TO authenticated
    USING (auth.uid() = id_usuario OR public.es_admin());

    CREATE POLICY "notificaciones_insert_authorized"
    ON public.notificaciones_citas FOR INSERT TO authenticated
    WITH CHECK (
      public.es_admin()
      OR auth.uid() = id_usuario
      OR public.es_doctor_registrado()
      OR public.es_secretaria_activa()
      OR (
        id_cita IS NOT NULL
        AND EXISTS (
          SELECT 1
          FROM public.citas c
          WHERE c.id = notificaciones_citas.id_cita
            AND public.es_paciente_propio_o_representado(c.id_paciente)
            AND c.id_doctor = notificaciones_citas.id_usuario
        )
      )
    );
  END IF;

  -- centros_medicos
  IF to_regclass('public.centros_medicos') IS NOT NULL THEN
    CREATE POLICY "centros_medicos_select_public"
    ON public.centros_medicos FOR SELECT TO anon, authenticated
    USING (true);

    CREATE POLICY "centros_medicos_insert_doctor_or_admin"
    ON public.centros_medicos FOR INSERT TO authenticated
    WITH CHECK (public.es_admin() OR public.es_doctor_registrado());

    CREATE POLICY "centros_medicos_update_admin_only"
    ON public.centros_medicos FOR UPDATE TO authenticated
    USING (public.es_admin())
    WITH CHECK (public.es_admin());

    CREATE POLICY "centros_medicos_delete_admin_only"
    ON public.centros_medicos FOR DELETE TO authenticated
    USING (public.es_admin());
  END IF;

  -- doctor_bloqueos
  IF to_regclass('public.doctor_bloqueos') IS NOT NULL THEN
    CREATE POLICY "doctor_bloqueos_select_public"
    ON public.doctor_bloqueos FOR SELECT TO anon, authenticated
    USING (true);

    CREATE POLICY "doctor_bloqueos_write_authorized"
    ON public.doctor_bloqueos FOR ALL TO authenticated
    USING (
      public.es_admin()
      OR (
        public.es_doctor_o_secretaria_activa(id_doctor)
        AND public.doctor_puede_escribir(id_doctor)
      )
    )
    WITH CHECK (
      public.es_admin()
      OR (
        public.es_doctor_o_secretaria_activa(id_doctor)
        AND public.doctor_puede_escribir(id_doctor)
      )
    );
  END IF;
END $$;
