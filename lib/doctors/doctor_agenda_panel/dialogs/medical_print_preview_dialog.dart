import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';
import '../../../services/web_print_helper.dart';

/// Diálogo modal con formato oficial para previsualizar e imprimir documentos médicos:
/// recetas, órdenes de laboratorio/estudios, permisos de reposo e interconsultas.
class MedicalPrintPreviewDialog extends StatefulWidget {
  final String tituloDocumento;
  final String doctorNombre;
  final String? doctorEspecialidad;
  final String? doctorLogoUrl;
  final String? doctorColegiatura;
  final String? doctorClinica;
  final String pacienteNombre;
  final String? pacienteIdentificacion;
  final String? diagnostico;
  final String contenidoPrincipal;
  final String? medicamentos;
  final String? tiempoTratamiento;
  final String? indicacionesAdicionales;
  final String? diasReposo;
  final DateTime fecha;
  final DateTime? fechaValidez;

  const MedicalPrintPreviewDialog({
    super.key,
    required this.tituloDocumento,
    required this.doctorNombre,
    this.doctorEspecialidad,
    this.doctorLogoUrl,
    this.doctorColegiatura,
    this.doctorClinica,
    required this.pacienteNombre,
    this.pacienteIdentificacion,
    this.diagnostico,
    required this.contenidoPrincipal,
    this.medicamentos,
    this.tiempoTratamiento,
    this.indicacionesAdicionales,
    this.diasReposo,
    required this.fecha,
    this.fechaValidez,
  });

  static Future<void> show(
    BuildContext context, {
    required String tituloDocumento,
    required String doctorNombre,
    String? doctorEspecialidad,
    String? doctorLogoUrl,
    String? doctorColegiatura,
    String? doctorClinica,
    required String pacienteNombre,
    String? pacienteIdentificacion,
    String? diagnostico,
    required String contenidoPrincipal,
    String? medicamentos,
    String? tiempoTratamiento,
    String? indicacionesAdicionales,
    String? diasReposo,
    DateTime? fecha,
    DateTime? fechaValidez,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => MedicalPrintPreviewDialog(
        tituloDocumento: tituloDocumento,
        doctorNombre: doctorNombre,
        doctorEspecialidad: doctorEspecialidad,
        doctorLogoUrl: doctorLogoUrl,
        doctorColegiatura: doctorColegiatura,
        doctorClinica: doctorClinica,
        pacienteNombre: pacienteNombre,
        pacienteIdentificacion: pacienteIdentificacion,
        diagnostico: diagnostico,
        contenidoPrincipal: contenidoPrincipal,
        medicamentos: medicamentos,
        tiempoTratamiento: tiempoTratamiento,
        indicacionesAdicionales: indicacionesAdicionales,
        diasReposo: diasReposo,
        fecha: fecha ?? DateTime.now(),
        fechaValidez: fechaValidez,
      ),
    );
  }

  @override
  State<MedicalPrintPreviewDialog> createState() =>
      _MedicalPrintPreviewDialogState();
}

class _MedicalPrintPreviewDialogState extends State<MedicalPrintPreviewDialog> {
  late String _doctorNombre;
  String? _doctorEspecialidad;
  String? _doctorLogoUrl;
  String? _doctorColegiatura;
  String? _doctorClinica;
  bool _esMediaHoja = false;

  @override
  void initState() {
    super.initState();
    _doctorNombre = widget.doctorNombre;
    _doctorEspecialidad = widget.doctorEspecialidad;
    _doctorLogoUrl = widget.doctorLogoUrl;
    _doctorColegiatura = widget.doctorColegiatura;
    _doctorClinica = widget.doctorClinica;
    _cargarDatosDoctor();
  }

  Future<void> _cargarDatosDoctor() async {
    final user = SupaFlow.client.auth.currentUser;
    if (user == null) return;

    final docId = user.id;
    String? nombre = _esNombreGenerico(_doctorNombre) ? null : _doctorNombre;
    String? esp = _doctorEspecialidad;
    String? logo = _doctorLogoUrl;
    String? col = _doctorColegiatura;
    String? clinica = _doctorClinica;

    try {
      final docClient = DualDatabaseConfig.instance.doctorClient;
      final docRow = await docClient
          .from('doctores')
          .select()
          .eq('id', docId)
          .maybeSingle();
      if (docRow != null) {
        final d = DoctoresRow(Map<String, dynamic>.from(docRow));
        if (esp == null || esp.trim().isEmpty) esp = d.especialidad;
        if (logo == null || logo.trim().isEmpty) logo = d.logoUrl;
        if (col == null || col.trim().isEmpty) col = d.nroColegiatura;
        if (clinica == null || clinica.trim().isEmpty || clinica.trim().startsWith('[')) {
          final rawRef = d.clinicasReferencia?.trim();
          if (rawRef != null && rawRef.isNotEmpty && !rawRef.startsWith('[')) {
            clinica = rawRef;
          } else {
            clinica = null;
          }
        }
      }
      if (clinica == null || clinica.trim().isEmpty) {
        final sedesRes = await docClient
            .from('doctor_sedes')
            .select('nombre_sede, es_principal')
            .eq('id_doctor', docId)
            .order('es_principal', ascending: false)
            .limit(1);
        if (sedesRes.isNotEmpty) {
          final sedeNombre = sedesRes.first['nombre_sede']?.toString().trim();
          if (sedeNombre != null && sedeNombre.isNotEmpty) {
            clinica = sedeNombre;
          }
        }
      }
    } catch (_) {}

    if (nombre == null) {
      try {
        final uRow = await SupaFlow.client
            .from('usuarios')
            .select('nombre')
            .eq('id', docId)
            .maybeSingle();
        if (uRow != null &&
            uRow['nombre'] != null &&
            uRow['nombre'].toString().trim().isNotEmpty) {
          nombre = uRow['nombre'].toString().trim();
        }
      } catch (_) {}
    }

    nombre ??= user.userMetadata?['nombre']?.toString().trim();
    if (logo == null || logo.trim().isEmpty) {
      logo = user.userMetadata?['logo_url']?.toString().trim();
    }
    if (esp == null || esp.trim().isEmpty) {
      esp = user.userMetadata?['especialidad']?.toString().trim();
    }

    if (!mounted) return;
    setState(() {
      if (nombre != null && nombre.isNotEmpty) {
        _doctorNombre = nombre.startsWith('Dr') ? nombre : 'Dr(a). $nombre';
      }
      _doctorEspecialidad = esp;
      _doctorLogoUrl = logo;
      _doctorColegiatura = col;
      _doctorClinica = clinica;
    });
  }

  bool _esNombreGenerico(String n) {
    final clean = n.trim().toLowerCase();
    return clean.isEmpty ||
        clean == 'doctor' ||
        clean == 'dr. médico tratante' ||
        clean == 'médico tratante' ||
        clean == 'doctor tratante';
  }

  String _construirCuerpoTexto() {
    final parts = <String>[];
    if (widget.diagnostico != null && widget.diagnostico!.trim().isNotEmpty) {
      parts.add('DIAGNÓSTICO:\n${widget.diagnostico!.trim()}');
    }
    if (widget.diasReposo != null && widget.diasReposo!.trim().isNotEmpty) {
      parts.add(
          'REPOSO MÉDICO:\n${widget.diasReposo!.trim()} días a partir de la fecha de emisión.');
    }
    if (widget.medicamentos != null && widget.medicamentos!.trim().isNotEmpty) {
      final dur = (widget.tiempoTratamiento != null &&
              widget.tiempoTratamiento!.trim().isNotEmpty)
          ? '\nDuración: ${widget.tiempoTratamiento!.trim()}'
          : '';
      parts.add('MEDICAMENTOS:\n${widget.medicamentos!.trim()}$dur');
    }
    if (widget.contenidoPrincipal.trim().isNotEmpty) {
      parts.add('INDICACIONES:\n${widget.contenidoPrincipal.trim()}');
    }
    if (widget.indicacionesAdicionales != null &&
        widget.indicacionesAdicionales!.trim().isNotEmpty) {
      parts.add(
          'RECOMENDACIONES:\n${widget.indicacionesAdicionales!.trim()}');
    }
    return parts.join('\n\n');
  }

  Future<void> _ejecutarImpresion(BuildContext context) async {
    final isEs = context.isEs;
    final localeStr = context.dateLocale;
    final fechaStr = DateFormat('dd/MM/yyyy HH:mm', localeStr).format(widget.fecha);
    final validoHastaStr = widget.fechaValidez != null
        ? DateFormat('dd/MM/yyyy', localeStr).format(widget.fechaValidez!)
        : null;
    final folioStr =
        'DOC-${widget.fecha.millisecondsSinceEpoch.toString().substring(7)}';

    await printHtmlDocument(
      tituloDocumento: widget.tituloDocumento,
      doctorNombre: _doctorNombre,
      doctorEspecialidad: _doctorEspecialidad,
      doctorColegiatura: _doctorColegiatura,
      doctorClinica: _doctorClinica,
      logoUrl: _doctorLogoUrl,
      pacienteNombre: widget.pacienteNombre,
      pacienteIdentificacion: widget.pacienteIdentificacion,
      fechaStr: fechaStr,
      validoHastaStr: validoHastaStr,
      folioStr: folioStr,
      cuerpoTexto: _construirCuerpoTexto(),
      esMediaHoja: _esMediaHoja,
    );

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _esMediaHoja
                ? (isEs ? '🖨️ Documento enviado a impresión (Media Hoja).' : '🖨️ Document sent to printer (Half Page).')
                : (isEs ? '🖨️ Documento enviado a impresión (Hoja Completa).' : '🖨️ Document sent to printer (Full Page).'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: const Color(0xFF0284C7),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final localeStr = context.dateLocale;
    final fechaStr = DateFormat('dd/MM/yyyy HH:mm', localeStr).format(widget.fecha);
    final validoHastaStr = widget.fechaValidez != null
        ? DateFormat('dd/MM/yyyy', localeStr).format(widget.fechaValidez!)
        : null;
    final folioStr =
        'DOC-${widget.fecha.millisecondsSinceEpoch.toString().substring(7)}';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: _esMediaHoja ? 500 : 650,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: theme.cardSurface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Barra de título modal y acciones
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: const BoxDecoration(
                  color: Color(0xFF0F172A),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.print_rounded,
                        color: Color(0xFF38BDF8), size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isEs ? 'Vista Previa para Impresión' : 'Print Preview',
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon:
                          const Icon(Icons.close_rounded, color: Colors.white70),
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: isEs ? 'Cerrar' : 'Close',
                    ),
                  ],
                ),
              ),
              // Selector de tamaño de hoja
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text(isEs ? 'Hoja Completa (A4)' : 'Full Page (A4)',
                          style: const TextStyle(fontSize: 11.5)),
                      selected: !_esMediaHoja,
                      onSelected: (v) {
                        if (v) setState(() => _esMediaHoja = false);
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(isEs ? 'Media Hoja (A5)' : 'Half Page (A5)',
                          style: const TextStyle(fontSize: 11.5)),
                      selected: _esMediaHoja,
                      onSelected: (v) {
                        if (v) setState(() => _esMediaHoja = true);
                      },
                    ),
                  ],
                ),
              ),
              // Hoja médica para imprimir
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Container(
                    padding: EdgeInsets.all(_esMediaHoja ? 16 : 24),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Encabezado institucional con logo y datos del doctor
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (_doctorLogoUrl != null &&
                                      _doctorLogoUrl!.isNotEmpty)
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        _doctorLogoUrl!,
                                        width: 58,
                                        height: 58,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            _buildLogoPlaceholder(),
                                      ),
                                    )
                                  else
                                    _buildLogoPlaceholder(),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _doctorNombre,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFF0F172A),
                                          ),
                                        ),
                                        Text(
                                          (_doctorEspecialidad != null &&
                                                  _doctorEspecialidad!
                                                      .trim()
                                                      .isNotEmpty)
                                              ? _doctorEspecialidad!
                                              : 'Médico Cirujano',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF0284C7),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (_doctorColegiatura != null &&
                                            _doctorColegiatura!
                                                .trim()
                                                .isNotEmpty)
                                          Text(
                                            'M.P.P.S / Colegiatura: $_doctorColegiatura',
                                            style: const TextStyle(
                                                fontSize: 10.5,
                                                color: Color(0xFF475569)),
                                          ),
                                        if (_doctorClinica != null &&
                                            _doctorClinica!.trim().isNotEmpty)
                                          Text(
                                            _doctorClinica!,
                                            style: const TextStyle(
                                                fontSize: 10.5,
                                                color: Color(0xFF64748B)),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Folio: $folioStr',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                Text(
                                  'Emisión: $fechaStr',
                                  style: const TextStyle(
                                      fontSize: 11, color: Color(0xFF64748B)),
                                ),
                                if (validoHastaStr != null) ...[
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(
                                          color: const Color(0xFFFCD34D)),
                                    ),
                                    child: Text(
                                      'Válido hasta: $validoHastaStr',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF92400E),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                        const Divider(
                            height: 24,
                            thickness: 1.5,
                            color: Color(0xFFCBD5E1)),

                        // Título del tipo de documento
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              widget.tituloDocumento.toUpperCase(),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF0369A1),
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Datos del Paciente
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: _buildInfoItem('Paciente:', widget.pacienteNombre),
                              ),
                              if (widget.pacienteIdentificacion != null && widget.pacienteIdentificacion!.isNotEmpty)
                                Expanded(
                                  flex: 2,
                                  child: _buildInfoItem('Identificación:', widget.pacienteIdentificacion!),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Diagnóstico si está presente
                        if (widget.diagnostico != null && widget.diagnostico!.trim().isNotEmpty) ...[
                          _buildSectionTitle('Diagnóstico / Impresión Clínica:'),
                          const SizedBox(height: 4),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text(
                              widget.diagnostico!,
                              style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Días de reposo si aplica
                        if (widget.diasReposo != null && widget.diasReposo!.trim().isNotEmpty) ...[
                          _buildSectionTitle('Periodo de Reposo Concedido:'),
                          const SizedBox(height: 4),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Text(
                              '${widget.diasReposo} días a partir de la fecha de emisión.',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E40AF),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Medicamentos y duración si están presentes
                        if (widget.medicamentos != null && widget.medicamentos!.trim().isNotEmpty) ...[
                          _buildSectionTitle('Medicamentos Prescritos & Duración:'),
                          const SizedBox(height: 4),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFBBF7D0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '💊 ${widget.medicamentos}',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF14532D)),
                                ),
                                if (widget.tiempoTratamiento != null && widget.tiempoTratamiento!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    '⏱️ Tiempo de tratamiento: ${widget.tiempoTratamiento}',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF15803D)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Contenido Principal (Receta, Orden, Exámenes, o Párrafo Completo)
                        _buildSectionTitle('Prescripción / Indicaciones Clínicas:'),
                        const SizedBox(height: 4),
                        Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(minHeight: 120),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            widget.contenidoPrincipal.trim().isEmpty
                                ? 'Sin indicaciones registradas.'
                                : widget.contenidoPrincipal,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ),

                        // Indicaciones adicionales si las hay
                        if (widget.indicacionesAdicionales != null && widget.indicacionesAdicionales!.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _buildSectionTitle('Pautas y Recomendaciones:'),
                          const SizedBox(height: 4),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text(
                              widget.indicacionesAdicionales!,
                              style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)),
                            ),
                          ),
                        ],

                        const SizedBox(height: 40),

                        // Firma y sello del médico
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 180,
                                  height: 1,
                                  color: const Color(0xFF475569),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _doctorNombre,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  'Firma y Sello Profesional',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Botones inferiores del modal
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: theme.surfaceTint,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(isEs ? 'Cerrar' : 'Close', style: TextStyle(color: theme.secondaryText)),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.print_rounded, size: 18),
                      label: Text(
                        isEs ? 'Imprimir Documento' : 'Print Document',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () => _ejecutarImpresion(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.bold),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: Color(0xFF475569),
      ),
    );
  }

  Widget _buildLogoPlaceholder() {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: const Icon(
        Icons.local_hospital_rounded,
        color: Color(0xFF0284C7),
        size: 28,
      ),
    );
  }
}
