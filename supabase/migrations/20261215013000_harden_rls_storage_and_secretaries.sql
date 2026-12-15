-- ==============================================================================
-- Hardening RLS Policies: Storage (examenes / documentos_medicos) & Secretaries
-- ==============================================================================

-- 1. Asegurar buckets privados para archivos médicos
INSERT INTO storage.buckets (id, name, public, file_size_limit)
VALUES ('examenes', 'examenes', false, 10485760)
ON CONFLICT (id) DO UPDATE SET public = false;

INSERT INTO storage.buckets (id, name, public, file_size_limit)
VALUES ('documentos_medicos', 'documentos_medicos', false, 10485760)
ON CONFLICT (id) DO UPDATE SET public = false;

-- 2. Reemplazar política permisiva de storage.objects por control estricto de propietario/vínculo clínico
DROP POLICY IF EXISTS "Acceso seguro a examenes de clinica" ON storage.objects;
DROP POLICY IF EXISTS "Lectura segura de examenes medicos" ON storage.objects;
DROP POLICY IF EXISTS "Subida segura de examenes medicos" ON storage.objects;
DROP POLICY IF EXISTS "Eliminacion segura de examenes medicos" ON storage.objects;

CREATE POLICY "Lectura segura de examenes medicos"
ON storage.objects FOR SELECT TO authenticated
USING (
  bucket_id IN ('examenes', 'documentos_medicos')
  AND (
    -- Paciente dueño de la carpeta pacientes/<id_paciente>/...
    (
      (storage.foldername(name))[1] = 'pacientes'
      AND (storage.foldername(name))[2] = auth.uid()::text
    )
    -- Representante familiar del paciente
    OR EXISTS (
      SELECT 1 FROM public.pacientes p
      WHERE p.id::text = (storage.foldername(name))[2]
        AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
    )
    -- Médico o secretaria activa con examen o cita asociada al paciente
    OR EXISTS (
      SELECT 1 FROM public.examenes_medicos e
      WHERE e.id_paciente::text = (storage.foldername(name))[2]
        AND (
          e.id_doctor = auth.uid()
          OR e.subido_por_usuario_id = auth.uid()
          OR EXISTS (
            SELECT 1 FROM public.secretaria_doctores sd
            WHERE sd.id_secretaria = auth.uid()
              AND sd.id_doctor = e.id_doctor
              AND sd.activo = true
          )
        )
    )
    OR EXISTS (
      SELECT 1 FROM public.citas c
      WHERE c.id_paciente::text = (storage.foldername(name))[2]
        AND (
          c.id_doctor = auth.uid()
          OR EXISTS (
            SELECT 1 FROM public.secretaria_doctores sd
            WHERE sd.id_secretaria = auth.uid()
              AND sd.id_doctor = c.id_doctor
              AND sd.activo = true
          )
        )
    )
    -- Subido por el propio usuario
    OR owner = auth.uid()
  )
);

CREATE POLICY "Subida segura de examenes medicos"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id IN ('examenes', 'documentos_medicos')
  AND (
    (
      (storage.foldername(name))[1] = 'pacientes'
      AND (storage.foldername(name))[2] = auth.uid()::text
    )
    OR EXISTS (
      SELECT 1 FROM public.pacientes p
      WHERE p.id::text = (storage.foldername(name))[2]
        AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
    )
    OR EXISTS (SELECT 1 FROM public.doctores d WHERE d.id = auth.uid())
    OR EXISTS (
      SELECT 1 FROM public.secretaria_doctores sd
      WHERE sd.id_secretaria = auth.uid()
        AND sd.activo = true
    )
  )
);

CREATE POLICY "Eliminacion segura de examenes medicos"
ON storage.objects FOR DELETE TO authenticated
USING (
  bucket_id IN ('examenes', 'documentos_medicos')
  AND (
    owner = auth.uid()
    OR (
      (storage.foldername(name))[1] = 'pacientes'
      AND (storage.foldername(name))[2] = auth.uid()::text
    )
    OR EXISTS (
      SELECT 1 FROM public.examenes_medicos e
      WHERE e.id_paciente::text = (storage.foldername(name))[2]
        AND e.id_doctor = auth.uid()
    )
  )
);

-- 3. Endurecer políticas de historias_clinicas, examenes_medicos y citas (exigir secretaria activa = true y mínimo privilegio)
DROP POLICY IF EXISTS "Doctor y secretaria gestionan historias" ON public.historias_clinicas;
DROP POLICY IF EXISTS "Doctor gestiona historias" ON public.historias_clinicas;
DROP POLICY IF EXISTS "Secretaria activa lee historias" ON public.historias_clinicas;
DROP POLICY IF EXISTS "Paciente lee sus historias" ON public.historias_clinicas;

CREATE POLICY "Doctor gestiona historias"
ON public.historias_clinicas FOR ALL TO authenticated
USING (auth.uid() = id_doctor)
WITH CHECK (auth.uid() = id_doctor);

CREATE POLICY "Secretaria activa lee historias"
ON public.historias_clinicas FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.secretaria_doctores sd
    WHERE sd.id_secretaria = auth.uid()
      AND sd.id_doctor = historias_clinicas.id_doctor
      AND sd.activo = true
  )
);

CREATE POLICY "Paciente lee sus historias"
ON public.historias_clinicas FOR SELECT TO authenticated
USING (
  auth.uid() = id_paciente
  OR EXISTS (
    SELECT 1 FROM public.pacientes p
    WHERE p.id = historias_clinicas.id_paciente
      AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
  )
);

DROP POLICY IF EXISTS "Acceso a examenes en base clinica" ON public.examenes_medicos;
DROP POLICY IF EXISTS "Doctor gestiona examenes" ON public.examenes_medicos;
DROP POLICY IF EXISTS "Secretaria activa gestiona examenes" ON public.examenes_medicos;
DROP POLICY IF EXISTS "Secretaria activa inserta examenes" ON public.examenes_medicos;
DROP POLICY IF EXISTS "Secretaria activa actualiza examenes" ON public.examenes_medicos;
DROP POLICY IF EXISTS "Paciente lee e inserta sus examenes" ON public.examenes_medicos;
DROP POLICY IF EXISTS "Paciente inserta sus examenes" ON public.examenes_medicos;

CREATE POLICY "Doctor gestiona examenes"
ON public.examenes_medicos FOR ALL TO authenticated
USING (auth.uid() = id_doctor)
WITH CHECK (auth.uid() = id_doctor);

CREATE POLICY "Secretaria activa gestiona examenes"
ON public.examenes_medicos FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.secretaria_doctores sd
    WHERE sd.id_secretaria = auth.uid()
      AND sd.id_doctor = examenes_medicos.id_doctor
      AND sd.activo = true
  )
);

CREATE POLICY "Secretaria activa inserta examenes"
ON public.examenes_medicos FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.secretaria_doctores sd
    WHERE sd.id_secretaria = auth.uid()
      AND sd.id_doctor = examenes_medicos.id_doctor
      AND sd.activo = true
  )
);

CREATE POLICY "Secretaria activa actualiza examenes"
ON public.examenes_medicos FOR UPDATE TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.secretaria_doctores sd
    WHERE sd.id_secretaria = auth.uid()
      AND sd.id_doctor = examenes_medicos.id_doctor
      AND sd.activo = true
  )
);

CREATE POLICY "Paciente lee e inserta sus examenes"
ON public.examenes_medicos FOR SELECT TO authenticated
USING (
  auth.uid() = id_paciente
  OR EXISTS (
    SELECT 1 FROM public.pacientes p
    WHERE p.id = examenes_medicos.id_paciente
      AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
  )
);

CREATE POLICY "Paciente inserta sus examenes"
ON public.examenes_medicos FOR INSERT TO authenticated
WITH CHECK (
  auth.uid() = id_paciente
  OR EXISTS (
    SELECT 1 FROM public.pacientes p
    WHERE p.id = examenes_medicos.id_paciente
      AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
  )
);

DROP POLICY IF EXISTS "Acceso a citas en base clinica" ON public.citas;
DROP POLICY IF EXISTS "Doctor gestiona citas" ON public.citas;
DROP POLICY IF EXISTS "Secretaria activa lee citas" ON public.citas;
DROP POLICY IF EXISTS "Secretaria activa inserta citas" ON public.citas;
DROP POLICY IF EXISTS "Secretaria activa actualiza citas" ON public.citas;
DROP POLICY IF EXISTS "Paciente lee citas" ON public.citas;
DROP POLICY IF EXISTS "Paciente inserta citas" ON public.citas;
DROP POLICY IF EXISTS "Paciente actualiza citas" ON public.citas;

CREATE POLICY "Doctor gestiona citas"
ON public.citas FOR ALL TO authenticated
USING (auth.uid() = id_doctor)
WITH CHECK (auth.uid() = id_doctor);

CREATE POLICY "Secretaria activa lee citas"
ON public.citas FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.secretaria_doctores sd
    WHERE sd.id_secretaria = auth.uid()
      AND sd.id_doctor = citas.id_doctor
      AND sd.activo = true
  )
);

CREATE POLICY "Secretaria activa inserta citas"
ON public.citas FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.secretaria_doctores sd
    WHERE sd.id_secretaria = auth.uid()
      AND sd.id_doctor = citas.id_doctor
      AND sd.activo = true
  )
);

CREATE POLICY "Secretaria activa actualiza citas"
ON public.citas FOR UPDATE TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.secretaria_doctores sd
    WHERE sd.id_secretaria = auth.uid()
      AND sd.id_doctor = citas.id_doctor
      AND sd.activo = true
  )
);

CREATE POLICY "Paciente lee citas"
ON public.citas FOR SELECT TO authenticated
USING (
  auth.uid() = id_paciente
  OR EXISTS (
    SELECT 1 FROM public.pacientes p
    WHERE p.id = citas.id_paciente
      AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
  )
);

CREATE POLICY "Paciente inserta citas"
ON public.citas FOR INSERT TO authenticated
WITH CHECK (
  auth.uid() = id_paciente
  OR EXISTS (
    SELECT 1 FROM public.pacientes p
    WHERE p.id = citas.id_paciente
      AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
  )
);

CREATE POLICY "Paciente actualiza citas"
ON public.citas FOR UPDATE TO authenticated
USING (
  auth.uid() = id_paciente
  OR EXISTS (
    SELECT 1 FROM public.pacientes p
    WHERE p.id = citas.id_paciente
      AND (p.id_usuario = auth.uid() OR p.id_usuario_representante = auth.uid())
  )
);
