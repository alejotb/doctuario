import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/i18n_service.dart';
import '../../services/medical_exam_service.dart';
import '../../services/medical_report_printer_service.dart';
import 'pdf_embed_stub.dart' if (dart.library.html) 'pdf_embed_web.dart';

/// Visor completo e integrado dentro de la aplicación para estudios y exámenes médicos.
/// Permite visualizar PDFs e imágenes médicas (radiografías, ecografías, laboratorios) dentro de la app,
/// descargar formatos especializados (ECG, DICOM, ZIP), imprimir y compartir externamente con vigencia configurable.
class MedicalExamViewerDialog extends StatefulWidget {
  final ExamenesMedicosRow examen;
  final UsuariosRow? paciente;
  final VoidCallback? onActualizado;
  final bool puedeMarcarRevisado;

  const MedicalExamViewerDialog({
    super.key,
    required this.examen,
    this.paciente,
    this.onActualizado,
    this.puedeMarcarRevisado = true,
  });

  static Future<void> show(
    BuildContext context, {
    required ExamenesMedicosRow examen,
    UsuariosRow? paciente,
    VoidCallback? onActualizado,
    bool puedeMarcarRevisado = true,
  }) =>
      showDialog(
        context: context,
        builder: (ctx) => MedicalExamViewerDialog(
          examen: examen,
          paciente: paciente,
          onActualizado: onActualizado,
          puedeMarcarRevisado: puedeMarcarRevisado,
        ),
      );

  @override
  State<MedicalExamViewerDialog> createState() => _MedicalExamViewerDialogState();
}

class _MedicalExamViewerDialogState extends State<MedicalExamViewerDialog> {
  final TransformationController _transformController = TransformationController();
  String? _secureUrl;
  bool _cargandoUrl = true;
  bool _guardandoRevisado = false;
  bool _guardandoHallazgos = false;
  bool _ocultarPdfTemporal = false;
  late String _estadoActual;
  late String _hallazgosActuales;
  late final TextEditingController _hallazgosCtrl;

  @override
  void initState() {
    super.initState();
    _estadoActual = widget.examen.estado ?? 'por_revisar';
    _hallazgosActuales = widget.examen.hallazgos ?? widget.examen.notas ?? '';
    _hallazgosCtrl = TextEditingController(text: _hallazgosActuales);
    _resolverUrl();
  }

  @override
  void dispose() {
    _transformController.dispose();
    _hallazgosCtrl.dispose();
    super.dispose();
  }

  Future<void> _resolverUrl() async {
    final url = widget.examen.archivoUrl;
    if (url == null || url.trim().isEmpty) {
      if (mounted) setState(() => _cargandoUrl = false);
      return;
    }
    try {
      final sUrl = await MedicalExamService.getSecureExamUrl(url);
      if (mounted) {
        setState(() {
          _secureUrl = sUrl;
          _cargandoUrl = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _secureUrl = url;
          _cargandoUrl = false;
        });
      }
    }
  }

  bool get _esImagen {
    final url = (_secureUrl ?? widget.examen.archivoUrl ?? '').toLowerCase();
    final fmt = (widget.examen.formato ?? '').toLowerCase();
    if (fmt == 'imagen') return true;
    return url.contains('.jpg') ||
        url.contains('.jpeg') ||
        url.contains('.png') ||
        url.contains('.webp') ||
        url.contains('.gif') ||
        url.contains('.bmp');
  }

  bool get _esPdf {
    final url = (_secureUrl ?? widget.examen.archivoUrl ?? '').toLowerCase();
    final fmt = (widget.examen.formato ?? '').toLowerCase();
    if (fmt == 'pdf') return true;
    return url.contains('.pdf');
  }

  Future<void> _guardarHallazgos() async {
    final texto = _hallazgosCtrl.text.trim();
    setState(() => _guardandoHallazgos = true);
    try {
      await MedicalExamService().guardarHallazgosYRevisar(
        idExamen: widget.examen.id,
        hallazgos: texto,
      );
      if (mounted) {
        setState(() {
          _hallazgosActuales = texto;
          _estadoActual = 'revisado';
          _guardandoHallazgos = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Hallazgos guardados en el estudio.'),
            backgroundColor: Colors.teal,
          ),
        );
        widget.onActualizado?.call();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _guardandoHallazgos = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al guardar hallazgos: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _marcarRevisado() async {
    final texto = _hallazgosCtrl.text.trim();
    setState(() => _guardandoRevisado = true);
    try {
      await MedicalExamService().marcarComoRevisado(
        idExamen: widget.examen.id,
        hallazgos: texto,
      );
      if (mounted) {
        setState(() {
          _hallazgosActuales = texto;
          _estadoActual = 'revisado';
          _guardandoRevisado = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Estudio validado como revisado.'),
            backgroundColor: Colors.teal,
          ),
        );
        widget.onActualizado?.call();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _guardandoRevisado = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al marcar revisado: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _abrirEnlaceExterno() async {
    final target = _secureUrl ?? widget.examen.archivoUrl;
    if (target == null || target.isEmpty) return;
    final uri = Uri.parse(target);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _mostrarDialogoCompartir() async {
    final rawUrl = widget.examen.archivoUrl;
    if (rawUrl == null || rawUrl.trim().isEmpty) return;

    int duracionSegundos = 7 * 24 * 3600; // 7 días por defecto
    String? enlaceGenerado;
    bool generando = false;

    final opcionesDuracion = <Map<String, dynamic>>[
      {'label': '24 Horas', 'seconds': 24 * 3600},
      {'label': '3 Días', 'seconds': 3 * 24 * 3600},
      {'label': '7 Días (Recomendado)', 'seconds': 7 * 24 * 3600},
      {'label': '30 Días (1 Mes)', 'seconds': 30 * 24 * 3600},
      {'label': '90 Días (3 Meses)', 'seconds': 90 * 24 * 3600},
    ];

    final theme = FlutterFlowTheme.of(context);
    if (mounted) setState(() => _ocultarPdfTemporal = true);
    try {
      await showDialog(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => StatefulBuilder(
          builder: (context, setModalState) => AlertDialog(
            backgroundColor: theme.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.share_rounded, color: theme.onPrimaryContainer, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Compartir examen médico',
                    style: theme.titleMd,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, size: 20, color: theme.secondaryText),
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Si deseas enviar este examen a un médico externo o familiar, elige la vigencia del enlace:',
                    style: theme.bodySm.copyWith(color: theme.secondaryText),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: duracionSegundos,
                    dropdownColor: theme.cardSurface,
                    style: theme.bodyMd,
                    decoration: InputDecoration(
                      labelText: 'Vigencia del enlace compartido',
                      filled: true,
                      fillColor: theme.primaryBackground,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: theme.borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: theme.borderColor),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: opcionesDuracion
                        .map((o) => DropdownMenuItem<int>(
                              value: o['seconds'] as int,
                              child: Text(o['label'] as String, style: theme.bodyMd),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() {
                          duracionSegundos = val;
                          enlaceGenerado = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primary,
                        foregroundColor: theme.onPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: generando
                          ? null
                          : () async {
                              setModalState(() => generando = true);
                              final link = await MedicalExamService.getSecureExamUrl(
                                rawUrl,
                                expiresIn: duracionSegundos,
                              );
                              await Clipboard.setData(ClipboardData(text: link));
                              setModalState(() {
                                enlaceGenerado = link;
                                generando = false;
                              });
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text('Enlace seguro copiado al portapapeles.'),
                                    backgroundColor: theme.secondary,
                                  ),
                                );
                              }
                            },
                      icon: generando
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: theme.onPrimary),
                            )
                          : const Icon(Icons.copy_rounded, size: 17),
                      label: Text(
                        enlaceGenerado == null
                            ? 'Generar y copiar enlace seguro'
                            : 'Enlace copiado (clic para copiar de nuevo)',
                        style: theme.labelLg.copyWith(color: theme.onPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Nota: El paciente y su médico asignado siempre tendrán acceso seguro dentro de Doctuario.',
                    style: theme.labelSm.copyWith(color: theme.primary),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('Cerrar', style: theme.labelLg),
              ),
            ],
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _ocultarPdfTemporal = false);
    }
  }

  Future<void> _imprimirReporte() async {
    final fechaStr = widget.examen.fechaEstudio != null
        ? DateFormat('dd/MM/yyyy').format(widget.examen.fechaEstudio!)
        : 'No especificada';
    final targetUrl = _secureUrl ?? widget.examen.archivoUrl;
    final hallazgos = widget.examen.hallazgos?.trim();
    final notas = widget.examen.notas?.trim();
    final textoResumen = [
      'ESTUDIO: ${widget.examen.titulo ?? "Estudio Clínico"}',
      'Categoría: ${widget.examen.tipoExamen ?? "General"} • Fecha: $fechaStr',
      if (hallazgos != null && hallazgos.isNotEmpty) '\nHallazgos:\n$hallazgos',
      if (notas != null && notas.isNotEmpty && notas != hallazgos) '\nNotas:\n$notas',
    ].join('\n');

    if (_esPdf && mounted) {
      setState(() => _ocultarPdfTemporal = true);
    }

    try {
      await MedicalReportPrinterService.instance.mostrarReporteImprimible(
        context: context,
        tituloDocumento: 'Informe de Estudio Médico',
        paciente: widget.paciente,
        doctorUsuario: null,
        doctorInfo: null,
        textoLibreInicial: textoResumen,
        contenidoCuerpo: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ESTUDIO: ${widget.examen.titulo ?? "Estudio Clínico"}',
              style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Categoría: ${widget.examen.tipoExamen ?? "General"} • Fecha: $fechaStr',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          if (_esImagen && targetUrl != null && targetUrl.isNotEmpty) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                targetUrl,
                height: 260,
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'HALLAZGOS Y CONCLUSIONES:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  _hallazgosActuales.isNotEmpty
                      ? _hallazgosActuales
                      : 'Sin observaciones descritas.',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
      notasPie: 'Documento expedido mediante la plataforma clínica Doctuario / MediConnect.',
    );
    } finally {
      if (_esPdf && mounted) {
        setState(() => _ocultarPdfTemporal = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final fechaStr = widget.examen.fechaEstudio != null
        ? DateFormat('dd/MM/yyyy').format(widget.examen.fechaEstudio!)
        : (isEs ? 'Fecha no especificada' : 'Date unspecified');
    final tipo = widget.examen.tipoExamen ?? 'General';
    final esRevisado = _estadoActual == 'revisado';

    return Dialog(
      backgroundColor: theme.cardSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900, maxHeight: 860),
        child: Column(
          children: [
            // Barra superior
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: Color(0xFF0F172A),
                border: Border(bottom: BorderSide(color: Color(0xFF334155))),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _esPdf
                          ? Icons.picture_as_pdf_rounded
                          : (_esImagen ? Icons.image_rounded : Icons.monitor_heart_rounded),
                      color: const Color(0xFF38BDF8),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.examen.titulo ?? (isEs ? 'Visor de Estudio Médico' : 'Medical Study Viewer'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '$tipo • $fechaStr${widget.paciente?.nombre != null ? " • ${widget.paciente!.nombre}" : ""}',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (widget.puedeMarcarRevisado) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: esRevisado ? const Color(0xFF065F46) : const Color(0xFF854D0E),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            esRevisado ? Icons.check_circle : Icons.schedule,
                            color: Colors.white,
                            size: 13,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            esRevisado
                                ? (isEs ? 'Revisado' : 'Reviewed')
                                : (isEs ? 'Pendiente' : 'Pending'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    tooltip: isEs ? 'Cerrar' : 'Close',
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            // Contenido central
            Expanded(
              child: Container(
                color: theme.primaryBackground,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildViewerContent(theme, isEs),
                      if (widget.puedeMarcarRevisado) ...[
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: theme.cardSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: theme.borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.psychology_alt_rounded,
                                        size: 18,
                                        color: Color(0xFF0284C7),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        isEs ? 'Hallazgos Clínicos y Dictamen' : 'Clinical Findings',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.bold,
                                          color: theme.primaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (widget.puedeMarcarRevisado)
                                    TextButton.icon(
                                      onPressed: _guardandoHallazgos ? null : _guardarHallazgos,
                                      icon: _guardandoHallazgos
                                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                          : const Icon(Icons.save_outlined, size: 16),
                                      label: Text(
                                        _guardandoHallazgos
                                            ? (isEs ? 'Guardando...' : 'Saving...')
                                            : (isEs ? 'Guardar Hallazgos' : 'Save Findings'),
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                ],
                              ),
                              const Divider(height: 18),
                              if (widget.puedeMarcarRevisado)
                                TextField(
                                  controller: _hallazgosCtrl,
                                  maxLines: 4,
                                  minLines: 2,
                                  onChanged: (v) => _hallazgosActuales = v,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.45,
                                    color: theme.primaryText,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: isEs
                                        ? 'Escribe aquí los hallazgos clínicos, interpretación o dictamen del estudio...'
                                        : 'Write clinical findings or interpretation here...',
                                    hintStyle: TextStyle(fontSize: 12, color: theme.secondaryText),
                                    filled: true,
                                    fillColor: theme.surfaceTint,
                                    contentPadding: const EdgeInsets.all(12),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide(color: theme.borderColor),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide(color: theme.borderColor),
                                    ),
                                  ),
                                )
                              else
                                Text(
                                  _hallazgosActuales.isNotEmpty
                                      ? _hallazgosActuales
                                      : (isEs
                                          ? 'Sin hallazgos clínicos registrados aún.'
                                          : 'No findings recorded yet.'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.45,
                                    color: theme.primaryText,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            // Barra inferior de acciones
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: theme.cardSurface,
                border: Border(top: BorderSide(color: theme.borderColor)),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!esRevisado && widget.puedeMarcarRevisado)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: _guardandoRevisado ? null : _marcarRevisado,
                          icon: _guardandoRevisado
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.done_all_rounded, size: 16),
                          label: Text(isEs ? 'Marcar Revisado' : 'Mark Reviewed'),
                        ),
                      if (widget.puedeMarcarRevisado)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0284C7),
                            side: BorderSide(color: const Color(0xFF0284C7).withValues(alpha: 0.45)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: _imprimirReporte,
                          icon: const Icon(Icons.print_outlined, size: 16),
                          label: Text(isEs ? 'Imprimir Informe' : 'Print Report'),
                        ),
                      if (widget.examen.archivoUrl != null &&
                          widget.examen.archivoUrl!.isNotEmpty &&
                          (widget.puedeMarcarRevisado || (widget.examen.getField<bool>('compartir_con_paciente') ?? true)))
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0D9488),
                            side: BorderSide(color: const Color(0xFF0D9488).withValues(alpha: 0.45)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: _mostrarDialogoCompartir,
                          icon: const Icon(Icons.share_rounded, size: 16),
                          label: Text(isEs ? 'Compartir Enlace' : 'Share Link'),
                        ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (widget.examen.archivoUrl != null &&
                          widget.examen.archivoUrl!.isNotEmpty)
                        TextButton.icon(
                          onPressed: _abrirEnlaceExterno,
                          icon: const Icon(Icons.download_rounded, size: 16),
                          label: Text(isEs ? 'Abrir / Descargar Original' : 'Download Original'),
                        ),
                      if (widget.puedeMarcarRevisado)
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(isEs ? 'Cerrar' : 'Close'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewerContent(FlutterFlowTheme theme, bool isEs) {
    if (_cargandoUrl) {
      return Container(
        height: 360,
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }

    final targetUrl = _secureUrl ?? widget.examen.archivoUrl;
    if (targetUrl == null || targetUrl.isEmpty) {
      return Container(
        height: 220,
        width: double.infinity,
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.borderColor),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.notes_rounded, size: 48, color: theme.secondaryText),
              const SizedBox(height: 10),
              Text(
                isEs
                    ? 'Estudio de reporte clínico (sin archivo gráfico adjunto)'
                    : 'Clinical text report (no image/PDF attachment)',
                style: TextStyle(fontSize: 13, color: theme.secondaryText),
              ),
            ],
          ),
        ),
      );
    }

    if (_esImagen) {
      return Container(
        height: 460,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF0B132B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF1E293B)),
        ),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                transformationController: _transformController,
                minScale: 0.8,
                maxScale: 4.5,
                child: Image.network(
                  targetUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (ctx, child, progress) => progress == null
                      ? child
                      : const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                  errorBuilder: (_, __, ___) => Center(
                    child: Text(
                      isEs ? 'No se pudo cargar la imagen médica' : 'Could not load medical image',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.zoom_in, color: Colors.white, size: 20),
                      tooltip: isEs ? 'Acercar' : 'Zoom in',
                      onPressed: () => _transformController.value =
                          (_transformController.value.clone()
                            ..scaleByDouble(1.2, 1.2, 1.0, 1.0)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.zoom_out, color: Colors.white, size: 20),
                      tooltip: isEs ? 'Alejar' : 'Zoom out',
                      onPressed: () => _transformController.value =
                          (_transformController.value.clone()
                            ..scaleByDouble(0.8, 0.8, 1.0, 1.0)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.restart_alt_rounded, color: Colors.white, size: 20),
                      tooltip: isEs ? 'Restablecer' : 'Reset',
                      onPressed: () => _transformController.value = Matrix4.identity(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_esPdf) {
      if (_ocultarPdfTemporal) {
        return const SizedBox(
          height: 460,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return buildEmbeddedPdfViewer(
        pdfUrl: targetUrl,
        onOpenExternal: _abrirEnlaceExterno,
        height: 460,
      );
    }

    // Formatos médicos especializados (ECG, DICOM, XML, DAT, ZIP, RAR)
    final extDisplay = targetUrl.split('?').first.split('.').last.toUpperCase();
    final formatoDisplay = (widget.examen.formato ?? extDisplay).toUpperCase();

    return Container(
      height: 300,
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.22 : 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.monitor_heart_rounded,
              color: Color(0xFF0284C7),
              size: 48,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.examen.titulo ?? (isEs ? 'Archivo de Estudio Médico Especializado' : 'Specialized Medical Study File'),
            style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.bold, color: theme.primaryText),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            isEs
                ? 'Formato médico ($formatoDisplay / .$extDisplay) almacenado de forma segura.\nDescárgalo para abrirlo en tu software médico especializado (DICOM / Electrocardiografía).'
                : 'Specialized medical format ($formatoDisplay / .$extDisplay) securely stored.\nDownload it to open in your specialized medical viewer (DICOM / ECG).',
            style: TextStyle(fontSize: 12.5, color: theme.secondaryText, height: 1.4),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F766E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: _abrirEnlaceExterno,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: Text(
              isEs ? 'Descargar Archivo Original' : 'Download Original File',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
