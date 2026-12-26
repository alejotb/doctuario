import 'package:flutter/material.dart';
import '/backend/supabase/supabase.dart';
import '/doctors/components/doctor_logo_config_dialog.dart';
import '/doctors/doctor_agenda_panel/dialogs/medical_print_preview_dialog.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/upload_data.dart';
import '/services/doctor_print_template_service.dart';
import '/services/i18n_service.dart';

/// Pestaña "Identidad médica" del perfil del Doctor (diseño Stitch).
/// Muestra vistas previas en vivo de:
/// 1. Todos los logotipos cargados + selector de logo activo + vista previa de membrete.
/// 2. Firma digital y sello profesional con vista previa real de cómo salen impresos.
/// 3. Personalizador rápido de plantillas por bloques / texto completo para los 6 documentos médicos.
class DoctorMedicalIdentityTab extends StatefulWidget {
  final String idDoctor;
  final String doctorNombre;
  final String? doctorEspecialidad;
  final String? doctorColegiatura;
  final String? doctorTelefono;
  final VoidCallback? onBrandingUpdated;

  const DoctorMedicalIdentityTab({
    super.key,
    required this.idDoctor,
    required this.doctorNombre,
    this.doctorEspecialidad,
    this.doctorColegiatura,
    this.doctorTelefono,
    this.onBrandingUpdated,
  });

  @override
  State<DoctorMedicalIdentityTab> createState() =>
      _DoctorMedicalIdentityTabState();
}

class _DoctorMedicalIdentityTabState extends State<DoctorMedicalIdentityTab> {
  DoctorBrandingProfile _branding = DoctorBrandingProfile.empty;
  bool _isLoading = true;
  bool _uploadingFirma = false;
  bool _uploadingSello = false;

  @override
  void initState() {
    super.initState();
    _loadBranding();
  }

  Future<void> _loadBranding() async {
    setState(() => _isLoading = true);
    final b = await DoctorPrintTemplateService.instance
        .loadBranding(widget.idDoctor, forceRefresh: true);
    if (mounted) {
      setState(() {
        _branding = b;
        _isLoading = false;
      });
    }
  }

  Future<void> _activarLogo(String url) async {
    final nextLogos = _branding.logos.map((m) {
      final copy = Map<String, dynamic>.from(m);
      copy['isActive'] = copy['url']?.toString() == url;
      return copy;
    }).toList();
    await DoctorPrintTemplateService.instance.saveBranding(
      widget.idDoctor,
      logoUrl: url,
      logos: nextLogos,
    );
    await _loadBranding();
    widget.onBrandingUpdated?.call();
  }

  Future<void> _subirImagenIdentidad({required bool esFirma}) async {
    final mediaList = await selectMediaWithSourceBottomSheet(
      context: context,
      storageFolderPath: esFirma ? 'doctores_firmas' : 'doctores_sellos',
      allowPhoto: true,
      imageQuality: 90,
    );
    if (mediaList == null || mediaList.isEmpty) return;

    setState(() {
      if (esFirma) {
        _uploadingFirma = true;
      } else {
        _uploadingSello = true;
      }
    });

    try {
      final url = await uploadSupabaseStorageFile(
        bucketName: kImagesBucket,
        selectedFile: mediaList.first,
      );
      if (url.isNotEmpty) {
        await DoctorPrintTemplateService.instance.saveBranding(
          widget.idDoctor,
          firmaUrl: esFirma ? url : null,
          selloUrl: esFirma ? null : url,
        );
        await _loadBranding();
        widget.onBrandingUpdated?.call();
        if (mounted) {
          final isEs = context.isEs;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                esFirma
                    ? (isEs
                        ? 'Firma digital actualizada y lista para tus documentos.'
                        : 'Digital signature updated.')
                    : (isEs
                        ? 'Sello profesional actualizado y listo para imprimir.'
                        : 'Professional stamp updated.'),
              ),
              backgroundColor: FlutterFlowTheme.of(context).success,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al subir imagen: $e'),
            backgroundColor: FlutterFlowTheme.of(context).error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploadingFirma = false;
          _uploadingSello = false;
        });
      }
    }
  }

  Future<void> _quitarImagenIdentidad({required bool esFirma}) async {
    final prevUrl = esFirma ? _branding.firmaUrl : _branding.selloUrl;
    await DoctorPrintTemplateService.instance.saveBranding(
      widget.idDoctor,
      clearFirma: esFirma,
      clearSello: !esFirma,
    );
    if (prevUrl != null && prevUrl.isNotEmpty) {
      try {
        await deleteSupabaseFileFromPublicUrl(prevUrl);
      } catch (_) {}
    }
    await _loadBranding();
    widget.onBrandingUpdated?.call();
  }

  Future<void> _abrirPersonalizadorPlantilla(String tipo) async {
    final isEs = context.isEs;
    await MedicalPrintPreviewDialog.show(
      context,
      tituloDocumento: DoctorDocumentTypes.title(tipo, isEs: isEs),
      tipoDocumento: tipo,
      idDoctor: widget.idDoctor,
      doctorNombre: widget.doctorNombre,
      doctorEspecialidad: widget.doctorEspecialidad,
      doctorLogoUrl: _branding.logoUrl,
      doctorColegiatura: widget.doctorColegiatura,
      pacienteNombre: isEs ? 'Paciente de ejemplo' : 'Sample Patient',
      pacienteIdentificacion: 'V-12.345.678',
      diagnostico: isEs
          ? 'Diagnóstico de muestra (personaliza bloques y guarda como plantilla)'
          : 'Sample diagnosis (customize blocks and save as template)',
      contenidoPrincipal: isEs
          ? 'Contenido de prueba para ajustar bloques visibles, orden y tamaño de hoja.'
          : 'Sample content to adjust visible blocks, ordering, and page size.',
      medicamentos: tipo == DoctorDocumentTypes.receta
          ? '• Medicamento de ejemplo 50 mg — 1 comp. cada 12 horas'
          : null,
      tiempoTratamiento:
          tipo == DoctorDocumentTypes.receta ? '14 días' : null,
      diasReposo: tipo == DoctorDocumentTypes.reposo ? '5' : null,
      reposoUnidad: tipo == DoctorDocumentTypes.reposo ? 'días' : null,
      motivoConsulta: isEs ? 'Control médico preventivo' : 'Preventive follow-up',
      examenFisico: 'PA: 120/80 mmHg | FC: 74 lpm | SpO₂: 99%',
      fecha: DateTime.now(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Vista previa en vivo del Membrete y Logotipos cargados
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEs
                              ? 'Logotipos y membrete institucional'
                              : 'Logos & clinical letterhead',
                          style: theme.titleMd,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isEs
                              ? 'Visualiza todos los logotipos que has subido y cómo aparece el membrete en tus documentos.'
                              : 'Preview all uploaded logos and how your letterhead renders on printed documents.',
                          style: theme.bodySm,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await DoctorLogoConfigDialog.show(
                        context,
                        idDoctor: widget.idDoctor,
                        initialLogoUrl: _branding.logoUrl,
                        onLogoUpdated: (_) => _loadBranding(),
                      );
                      await _loadBranding();
                      widget.onBrandingUpdated?.call();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.add_photo_alternate_outlined,
                        size: 16),
                    label: Text(
                      isEs ? 'Subir / gestionar logos' : 'Upload / manage logos',
                      style: theme.labelMd.copyWith(color: theme.onPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Vista previa real del encabezado (hoja blanca)
              Text(
                isEs
                    ? 'Vista previa del encabezado en documento impreso:'
                    : 'Printed document header preview:',
                style: theme.labelMd.copyWith(color: theme.secondaryText),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.outlineStrong, width: 1.2),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        if (_branding.logoUrl != null &&
                            _branding.logoUrl!.isNotEmpty)
                          Container(
                            width: 60,
                            height: 60,
                            margin: const EdgeInsets.only(right: 14),
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Image.network(
                              _branding.logoUrl!,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.medical_services_outlined,
                                color: Color(0xFF0369A1),
                              ),
                            ),
                          )
                        else
                          Container(
                            width: 52,
                            height: 52,
                            margin: const EdgeInsets.only(right: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE7F2FF),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.medical_services_outlined,
                                color: Color(0xFF0369A1), size: 26),
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dr(a). ${widget.doctorNombre}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              if (widget.doctorEspecialidad != null &&
                                  widget.doctorEspecialidad!.isNotEmpty)
                                Text(
                                  widget.doctorEspecialidad!,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0369A1),
                                  ),
                                ),
                              Text(
                                [
                                  if (widget.doctorColegiatura != null &&
                                      widget.doctorColegiatura!.isNotEmpty)
                                    'CM / MPPS: ${widget.doctorColegiatura}',
                                  if (widget.doctorTelefono != null &&
                                      widget.doctorTelefono!.isNotEmpty)
                                    widget.doctorTelefono!,
                                ].join(' · '),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(height: 2, color: const Color(0xFF0369A1)),
                  ],
                ),
              ),

              const SizedBox(height: 14),
              // Galería de todos los logotipos cargados
              Text(
                isEs
                    ? 'Logotipos registrados (${_branding.logos.length}) — Toca cualquiera para activarlo:'
                    : 'Saved logos (${_branding.logos.length}) — Tap any to activate:',
                style: theme.labelMd.copyWith(color: theme.secondaryText),
              ),
              const SizedBox(height: 8),
              if (_branding.logos.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.surfaceVariant,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Text(
                    isEs
                        ? 'Aún no has subido logotipos. Sube el logo de tu consultorio o clínica para verlo aquí.'
                        : 'No logos uploaded yet. Upload your clinic logo to see it here.',
                    style: theme.bodySm,
                  ),
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _branding.logos.map((entry) {
                    final url = entry['url']?.toString() ?? '';
                    final uso = entry['uso']?.toString() ??
                        (isEs ? 'Membrete médico' : 'Letterhead');
                    final isActive = url == _branding.logoUrl ||
                        entry['isActive'] == true;
                    return InkWell(
                      onTap: () => _activarLogo(url),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 156,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isActive
                              ? theme.primaryContainer
                                  .withValues(alpha: theme.isDark ? 0.35 : 0.45)
                              : theme.surfaceVariant,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isActive ? theme.primary : theme.borderColor,
                            width: isActive ? 1.6 : 1.0,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: double.infinity,
                              height: 68,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Image.network(
                                url,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Icon(
                                    Icons.broken_image_outlined,
                                    color: Colors.grey),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              uso,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.labelSm,
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? theme.primary
                                    : theme.cardSurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                isActive
                                    ? (isEs ? 'Activo' : 'Active')
                                    : (isEs ? 'Usar este' : 'Use this'),
                                style: theme.labelSm.copyWith(
                                  fontSize: 10,
                                  color: isActive
                                      ? theme.onPrimary
                                      : theme.secondaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 2. Firma digital y Sello profesional con vista previa real de impresión
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEs
                    ? 'Firma digital y sello profesional'
                    : 'Digital signature & professional stamp',
                style: theme.titleMd,
              ),
              const SizedBox(height: 2),
              Text(
                isEs
                    ? 'Sube imágenes (preferiblemente PNG con fondo transparente o blanco) para firmar y sellar tus récipes, informes, reposos y constancias.'
                    : 'Upload transparent/white-background PNG images to sign and stamp your prescriptions, reports, and certificates.',
                style: theme.bodySm,
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, c) {
                  final stacked = c.maxWidth < 560;
                  final firmaBox = _buildAssetUploadBox(
                    theme: theme,
                    isEs: isEs,
                    title: isEs ? 'Firma digital' : 'Digital signature',
                    imageUrl: _branding.firmaUrl,
                    uploading: _uploadingFirma,
                    emptyHint: isEs
                        ? 'Sin firma cargada'
                        : 'No signature uploaded',
                    onUpload: () => _subirImagenIdentidad(esFirma: true),
                    onRemove: _branding.firmaUrl != null
                        ? () => _quitarImagenIdentidad(esFirma: true)
                        : null,
                  );
                  final selloBox = _buildAssetUploadBox(
                    theme: theme,
                    isEs: isEs,
                    title: isEs ? 'Sello húmedo / profesional' : 'Clinic stamp',
                    imageUrl: _branding.selloUrl,
                    uploading: _uploadingSello,
                    emptyHint:
                        isEs ? 'Sin sello cargado' : 'No stamp uploaded',
                    onUpload: () => _subirImagenIdentidad(esFirma: false),
                    onRemove: _branding.selloUrl != null
                        ? () => _quitarImagenIdentidad(esFirma: false)
                        : null,
                  );
                  return stacked
                      ? Column(
                          children: [
                            firmaBox,
                            const SizedBox(height: 12),
                            selloBox,
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(child: firmaBox),
                            const SizedBox(width: 12),
                            Expanded(child: selloBox),
                          ],
                        );
                },
              ),
              const SizedBox(height: 14),
              Text(
                isEs
                    ? 'Así se verá el pie de firma en tus documentos impresos:'
                    : 'Preview of your signature block on printed documents:',
                style: theme.labelMd.copyWith(color: theme.secondaryText),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.outlineStrong, width: 1.2),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_branding.selloUrl != null &&
                        _branding.selloUrl!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 18),
                        child: Image.network(
                          _branding.selloUrl!,
                          height: 66,
                          width: 80,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    Column(
                      children: [
                        if (_branding.firmaUrl != null &&
                            _branding.firmaUrl!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Image.network(
                              _branding.firmaUrl!,
                              height: 54,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox(height: 28),
                            ),
                          )
                        else
                          const SizedBox(height: 28),
                        Container(
                          width: 210,
                          height: 1.2,
                          color: const Color(0xFF0F172A),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Dr(a). ${widget.doctorNombre}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          [
                            if (widget.doctorEspecialidad != null &&
                                widget.doctorEspecialidad!.isNotEmpty)
                              widget.doctorEspecialidad!,
                            if (widget.doctorColegiatura != null &&
                                widget.doctorColegiatura!.isNotEmpty)
                              'CM ${widget.doctorColegiatura}',
                          ].join(' · '),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 3. Plantillas de impresión personalizables por documento
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.dashboard_customize_outlined,
                      color: theme.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isEs
                          ? 'Mis plantillas de impresión (6 documentos)'
                          : 'My print templates (6 documents)',
                      style: theme.titleMd,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isEs
                    ? 'Configura para cada tipo de documento qué bloques aparecen, su orden, si usas formato Por Bloques o Texto Completo y tamaño A4 o Media Carta.'
                    : 'Customize which blocks appear, their order, Blocks vs Full-Text mode, and paper size for each document type.',
                style: theme.bodySm,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: DoctorDocumentTypes.all.map((tipo) {
                  return OutlinedButton.icon(
                    onPressed: () => _abrirPersonalizadorPlantilla(tipo),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.primaryText,
                      side: BorderSide(color: theme.borderColor),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: Icon(
                      tipo == DoctorDocumentTypes.informe
                          ? Icons.article_outlined
                          : tipo == DoctorDocumentTypes.reposo
                              ? Icons.hotel_outlined
                              : tipo == DoctorDocumentTypes.constancia
                                  ? Icons.verified_outlined
                                  : tipo == DoctorDocumentTypes.orden
                                      ? Icons.biotech_outlined
                                      : tipo ==
                                              DoctorDocumentTypes.interconsulta
                                          ? Icons.alt_route_rounded
                                          : Icons.medication_outlined,
                      size: 16,
                      color: theme.primary,
                    ),
                    label: Text(
                      '${DoctorDocumentTypes.shortLabel(tipo, isEs: isEs)} · ${isEs ? "Editar plantilla" : "Edit"}',
                      style: theme.labelMd,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAssetUploadBox({
    required FlutterFlowTheme theme,
    required bool isEs,
    required String title,
    required String? imageUrl,
    required bool uploading,
    required String emptyHint,
    required VoidCallback onUpload,
    VoidCallback? onRemove,
  }) {
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.surfaceVariant,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: theme.labelLg),
              if (hasImage && onRemove != null)
                IconButton(
                  tooltip: isEs ? 'Quitar' : 'Remove',
                  icon: Icon(Icons.delete_outline_rounded,
                      size: 17, color: theme.error),
                  visualDensity: VisualDensity.compact,
                  onPressed: onRemove,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            height: 82,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.borderColor),
            ),
            child: uploading
                ? const CircularProgressIndicator(strokeWidth: 2)
                : hasImage
                    ? Image.network(
                        imageUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Text(emptyHint,
                            style: const TextStyle(color: Colors.grey)),
                      )
                    : Text(
                        emptyHint,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF64748B)),
                      ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: uploading ? null : onUpload,
              icon: Icon(
                  hasImage ? Icons.sync_rounded : Icons.upload_rounded,
                  size: 15),
              label: Text(
                hasImage
                    ? (isEs ? 'Cambiar imagen' : 'Replace image')
                    : (isEs ? 'Subir imagen' : 'Upload image'),
                style: theme.labelMd.copyWith(color: theme.primary),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.primary,
                side: BorderSide(color: theme.borderColor),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
