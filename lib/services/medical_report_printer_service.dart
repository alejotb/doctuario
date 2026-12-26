import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../backend/supabase/supabase.dart';
import '../flutter_flow/flutter_flow_theme.dart';
import 'doctor_print_template_service.dart';
import 'i18n_service.dart';
import 'web_print_helper.dart';

/// Servicio para generar, previsualizar e imprimir reportes médicos
/// (Historias Clínicas, Evoluciones y Resultados de Estudios) con membrete/logo.
class MedicalReportPrinterService {
  MedicalReportPrinterService._();
  static final MedicalReportPrinterService instance =
      MedicalReportPrinterService._();

  /// Muestra una vista previa lista para imprimir o compartir.
  /// Permite elegir entre Hoja Completa o Media Hoja y entre formato por Bloques o Texto Libre.
  Future<void> mostrarReporteImprimible({
    required BuildContext context,
    required String tituloDocumento,
    required UsuariosRow? paciente,
    required UsuariosRow? doctorUsuario,
    required DoctoresRow? doctorInfo,
    String? logoUrl,
    required Widget contenidoCuerpo,
    required String textoLibreInicial,
    String? notasPie,
  }) async {
    DoctoresRow? docInfoEfectivo = doctorInfo;
    UsuariosRow? docUsrEfectivo = doctorUsuario;

    // Si faltan datos de especialidad o logo_url, consultarlos directamente del doctor autenticado o indicado
    final docId = docInfoEfectivo?.id ??
        docUsrEfectivo?.id ??
        SupaFlow.client.auth.currentUser?.id;
    if (docId != null &&
        docId.isNotEmpty &&
        ((docInfoEfectivo?.logoUrl?.trim().isEmpty ?? true) ||
            (docInfoEfectivo?.especialidad?.trim().isEmpty ?? true))) {
      try {
        final docClient = DualDatabaseConfig.instance.doctorClient;
        final res = await docClient
            .from('doctores')
            .select()
            .eq('id', docId)
            .maybeSingle();
        if (res != null) {
          docInfoEfectivo = DoctoresRow(Map<String, dynamic>.from(res));
        }
      } catch (_) {}
    }

    if (docUsrEfectivo == null && docId != null && docId.isNotEmpty) {
      try {
        final uRes = await SupaFlow.client
            .from('usuarios')
            .select()
            .eq('id', docId)
            .maybeSingle();
        if (uRes != null) {
          docUsrEfectivo = UsuariosRow(Map<String, dynamic>.from(uRes));
        }
      } catch (_) {}
    }

    DoctorBrandingProfile branding = DoctorBrandingProfile.empty;
    if (docId != null && docId.isNotEmpty) {
      try {
        branding = await DoctorPrintTemplateService.instance.loadBranding(docId);
      } catch (_) {}
    }

    final metaLogo = SupaFlow.client.auth.currentUser?.userMetadata?['logo_url']
        ?.toString()
        .trim();
    final effectiveLogo = (logoUrl != null && logoUrl.trim().isNotEmpty)
        ? logoUrl.trim()
        : ((branding.logoUrl?.trim().isNotEmpty ?? false)
            ? branding.logoUrl!.trim()
            : ((docInfoEfectivo?.logoUrl?.trim().isNotEmpty ?? false)
                ? docInfoEfectivo!.logoUrl!.trim()
                : ((metaLogo != null && metaLogo.isNotEmpty) ? metaLogo : null)));
    final effectivePie = (notasPie != null && notasPie.trim().isNotEmpty)
        ? notasPie.trim()
        : branding.piePersonalizado;

    bool esMediaHoja = false;
    bool usarTextoLibre = false;
    final textoLibreCtrl = TextEditingController(
      text: textoLibreInicial,
    );

    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final theme = FlutterFlowTheme.of(ctx);
            final isEs = ctx.isEs;
            final anchoHoja = esMediaHoja ? 460.0 : 650.0;
            final paddingHoja = esMediaHoja ? 16.0 : 24.0;

            return Dialog(
              backgroundColor: theme.cardSurface,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 680,
                constraints: const BoxConstraints(maxHeight: 780),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Barra de herramientas superior (Imprimir / Cerrar)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Icon(Icons.print_outlined,
                                  color: theme.isDark
                                      ? const Color(0xFF38BDF8)
                                      : const Color(0xFF0284C7),
                                  size: 22),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  tituloDocumento,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: theme.primaryText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton.icon(
                              onPressed: () async {
                                final nombreDoc = docUsrEfectivo?.nombre ??
                                    SupaFlow.client.auth.currentUser
                                        ?.userMetadata?['nombre']
                                        ?.toString() ??
                                    (isEs ? 'Doctor Tratante' : 'Attending Physician');
                                final docNombreFmt = nombreDoc.startsWith('Dr')
                                    ? nombreDoc
                                    : 'Dr(a). $nombreDoc';
                                final cuerpo = textoLibreCtrl.text.trim().isNotEmpty
                                    ? textoLibreCtrl.text.trim()
                                    : (effectivePie ?? tituloDocumento);
                                await printHtmlDocument(
                                  tituloDocumento: tituloDocumento,
                                  doctorNombre: docNombreFmt,
                                  doctorEspecialidad: docInfoEfectivo?.especialidad,
                                  doctorColegiatura: docInfoEfectivo?.nroColegiatura,
                                  doctorClinica: docInfoEfectivo?.clinicasReferencia,
                                  logoUrl: effectiveLogo,
                                  firmaUrl: branding.firmaUrl,
                                  selloUrl: branding.selloUrl,
                                  piePersonalizado: effectivePie,
                                  pacienteNombre: paciente?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
                                  pacienteIdentificacion: paciente?.cedula,
                                  fechaStr: DateFormat('dd/MM/yyyy - hh:mm a')
                                      .format(DateTime.now()),
                                  cuerpoTexto: cuerpo,
                                  esMediaHoja: esMediaHoja,
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        esMediaHoja
                                            ? (isEs
                                                ? '🖨️ Documento enviado a impresión (Media Hoja).'
                                                : '🖨️ Document sent to printer (Half Page).')
                                            : (isEs
                                                ? '🖨️ Documento enviado a impresión (Hoja Completa).'
                                                : '🖨️ Document sent to printer (Full Page).'),
                                      ),
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.print, size: 18),
                              label: Text(isEs ? 'Imprimir' : 'Print'),
                              style: TextButton.styleFrom(
                                foregroundColor: theme.isDark
                                    ? const Color(0xFF38BDF8)
                                    : const Color(0xFF0284C7),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(dialogCtx).pop(),
                              icon: Icon(Icons.close, color: theme.secondaryText),
                              tooltip: isEs ? 'Cerrar' : 'Close',
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Controles de tamaño de hoja y formato (Bloques vs Texto libre)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ChoiceChip(
                          label: Text(isEs ? 'Hoja Completa' : 'Full Page',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: !esMediaHoja
                                      ? (theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1))
                                      : theme.primaryText)),
                          selected: !esMediaHoja,
                          backgroundColor: theme.surfaceTint,
                          selectedColor: const Color(0xFF0284C7)
                              .withValues(alpha: theme.isDark ? 0.25 : 0.16),
                          onSelected: (v) {
                            if (v) setDialogState(() => esMediaHoja = false);
                          },
                        ),
                        ChoiceChip(
                          label: Text(isEs ? 'Media Hoja' : 'Half Page',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: esMediaHoja
                                      ? (theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1))
                                      : theme.primaryText)),
                          selected: esMediaHoja,
                          backgroundColor: theme.surfaceTint,
                          selectedColor: const Color(0xFF0284C7)
                              .withValues(alpha: theme.isDark ? 0.25 : 0.16),
                          onSelected: (v) {
                            if (v) setDialogState(() => esMediaHoja = true);
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(isEs ? 'Por Bloques' : 'Structured',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: !usarTextoLibre
                                      ? (theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1))
                                      : theme.primaryText)),
                          selected: !usarTextoLibre,
                          backgroundColor: theme.surfaceTint,
                          selectedColor: const Color(0xFF0284C7)
                              .withValues(alpha: theme.isDark ? 0.25 : 0.16),
                          onSelected: (v) {
                            if (v) setDialogState(() => usarTextoLibre = false);
                          },
                        ),
                        ChoiceChip(
                          label: Text(isEs ? 'Texto Completo' : 'Free Text',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: usarTextoLibre
                                      ? (theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1))
                                      : theme.primaryText)),
                          selected: usarTextoLibre,
                          backgroundColor: theme.surfaceTint,
                          selectedColor: const Color(0xFF0284C7)
                              .withValues(alpha: theme.isDark ? 0.25 : 0.16),
                          onSelected: (v) {
                            if (v) setDialogState(() => usarTextoLibre = true);
                          },
                        ),
                      ],
                    ),
                    Divider(height: 20, color: theme.borderColor),

                    // Hoja médica con membrete (Área scrolleable — papel blanco + tinta negra fija)
                    Expanded(
                      child: SingleChildScrollView(
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: anchoHoja,
                            padding: EdgeInsets.all(paddingHoja),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: DefaultTextStyle.merge(
                              style: const TextStyle(color: Color(0xFF0F172A)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // 1. MEMBRETE / ENCABEZADO INSTITUCIONAL
                                  _buildEncabezadoMembrete(
                                    doctorUsuario: docUsrEfectivo,
                                    doctorInfo: docInfoEfectivo,
                                    logoUrl: effectiveLogo,
                                  ),
                                  const Divider(
                                      thickness: 2, color: Color(0xFF0284C7)),
                                  const SizedBox(height: 12),

                                  // 2. DATOS DEL PACIENTE
                                  _buildFichaPaciente(paciente),
                                  const SizedBox(height: 16),
                                  const Divider(color: Colors.black12),
                                  const SizedBox(height: 12),

                                  // 3. CONTENIDO DEL REPORTE (Bloques o Texto Completo editable)
                                  if (usarTextoLibre)
                                    TextField(
                                      controller: textoLibreCtrl,
                                      maxLines: null,
                                      minLines: esMediaHoja ? 6 : 10,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.5,
                                        color: Color(0xFF0F172A),
                                      ),
                                      decoration: InputDecoration(
                                        hintText: isEs
                                            ? 'Escribe o ajusta el contenido completo del récipe o informe...'
                                            : 'Write or adjust the full prescription or report content...',
                                        hintStyle: const TextStyle(
                                            color: Color(0xFF64748B)),
                                        filled: true,
                                        fillColor: Colors.white,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8),
                                          borderSide: BorderSide(
                                              color: Colors.grey.shade300),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8),
                                          borderSide: BorderSide(
                                              color: Colors.grey.shade300),
                                        ),
                                        contentPadding: const EdgeInsets.all(12),
                                      ),
                                    )
                                  else
                                    contenidoCuerpo,

                                  SizedBox(height: esMediaHoja ? 18 : 30),
                                  // 4. PIE DE PÁGINA Y FIRMA MÉDICA
                                  _buildPieDeFirma(
                                    docUsrEfectivo,
                                    docInfoEfectivo,
                                    effectivePie,
                                    firmaUrl: branding.firmaUrl,
                                    selloUrl: branding.selloUrl,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    textoLibreCtrl.dispose();
  }

  /// Construye el membrete superior del reporte
  Widget _buildEncabezadoMembrete({
    required UsuariosRow? doctorUsuario,
    required DoctoresRow? doctorInfo,
    String? logoUrl,
  }) {
    final nombreDoc = doctorUsuario?.nombre ?? 'Doctor Tratante';
    final metaEsp = SupaFlow.client.auth.currentUser?.userMetadata?['especialidad']
        ?.toString()
        .trim();
    final especialidad = (doctorInfo?.especialidad?.trim().isNotEmpty ?? false)
        ? doctorInfo!.especialidad!.trim()
        : ((metaEsp != null && metaEsp.isNotEmpty)
            ? metaEsp
            : 'Especialidad Médica');
    final colegiatura = doctorInfo?.nroColegiatura;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Logo del consultorio (si el doctor no subió logo, se muestra el emblema con su especialidad)
        if (logoUrl != null && logoUrl.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              logoUrl,
              width: 70,
              height: 70,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _buildPlaceholderLogo(),
            ),
          )
        else
          _buildPlaceholderLogo(),

        const SizedBox(width: 16),

        // Datos del médico y clínica
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dr(a). $nombreDoc',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                especialidad,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF0284C7),
                ),
              ),
              if (colegiatura != null && colegiatura.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'M.P.P.S / Nro. Colegiatura: $colegiatura',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
              Text(
                'Fecha de emisión: ${DateFormat('dd/MM/yyyy - hh:mm a').format(DateTime.now())}',
                style: const TextStyle(fontSize: 11, color: Colors.black45),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlaceholderLogo() {
    return Container(
      width: 70,
      height: 70,
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: const Icon(Icons.local_hospital_rounded,
          color: Color(0xFF0284C7), size: 36),
    );
  }

  /// Construye la ficha del paciente en el encabezado
  Widget _buildFichaPaciente(UsuariosRow? paciente) {
    final nombre = paciente?.nombre ?? 'Paciente No Identificado';
    final cedula = paciente?.cedula ?? 'No registrada';
    final telefono = paciente?.telefono ?? 'No registrado';
    final fechaNac = paciente?.fechaNacimiento;
    String edadStr = 'No registrada';
    if (fechaNac != null) {
      final ahora = DateTime.now();
      int edad = ahora.year - fechaNac.year;
      if (ahora.month < fechaNac.month ||
          (ahora.month == fechaNac.month && ahora.day < fechaNac.day)) {
        edad--;
      }
      edadStr = '$edad años';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DATOS DEL PACIENTE',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF475569),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text('Nombre: $nombre',
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A))),
              ),
              Expanded(
                child: Text('Cédula: $cedula',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF334155))),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text('Edad: $edadStr',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF334155))),
              ),
              Expanded(
                child: Text('Teléfono: $telefono',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF334155))),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Construye el pie de firma profesional
  Widget _buildPieDeFirma(
    UsuariosRow? doctorUsuario,
    DoctoresRow? doctorInfo,
    String? notasPie, {
    String? firmaUrl,
    String? selloUrl,
  }) {
    final nombreDoc = doctorUsuario?.nombre ?? 'Doctor Tratante';
    final colegiatura = doctorInfo?.nroColegiatura ?? '';
    final tieneFirma = firmaUrl != null && firmaUrl.trim().isNotEmpty;
    final tieneSello = selloUrl != null && selloUrl.trim().isNotEmpty;

    return Column(
      children: [
        if (notasPie != null && notasPie.isNotEmpty) ...[
          Text(
            notasPie,
            style: const TextStyle(
                fontSize: 10.5,
                fontStyle: FontStyle.italic,
                color: Colors.black54),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
        ],
        Center(
          child: Column(
            children: [
              if (tieneFirma || tieneSello) ...[
                Wrap(
                  spacing: 16,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  alignment: WrapAlignment.center,
                  children: [
                    if (tieneFirma)
                      Image.network(
                        firmaUrl,
                        height: 54,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    if (tieneSello)
                      Image.network(
                        selloUrl,
                        height: 58,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
              ],
              Container(width: 200, height: 1, color: Colors.black87),
              const SizedBox(height: 6),
              Text(
                'Dr(a). $nombreDoc',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              if (colegiatura.isNotEmpty)
                Text(
                  'Firma y Sello / Colegiatura: $colegiatura',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
