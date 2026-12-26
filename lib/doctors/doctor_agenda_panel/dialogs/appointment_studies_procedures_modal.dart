import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/emergency_appointment_service.dart';
import '../../../services/i18n_service.dart';
import '../../../services/medical_exam_service.dart';
import '../../../services/doctor_studies_service.dart';
import '../../components/doctor_studies_config_dialog.dart';

/// Modelo para un procedimiento o estudio seleccionado en la consulta
class ProcedimientoEstudioItem {
  final String titulo;
  final String categoria;
  final int duracionMinutos;
  PlatformFile? archivo;
  bool subido = false;
  bool subiendo = false;
  bool tiempoAplicado = false;

  ProcedimientoEstudioItem({
    required this.titulo,
    required this.categoria,
    required this.duracionMinutos,
    this.archivo,
    this.subido = false,
    this.subiendo = false,
    this.tiempoAplicado = false,
  });
}

/// Modal que permite al doctor o secretaria agregar estudios/procedimientos
/// a la cita actual, recalcular en cascada los horarios de las citas siguientes
/// y subir de forma inmediata los documentos de cada estudio con su título exacto.
class AppointmentStudiesProceduresModal extends StatefulWidget {
  final CitasRow cita;
  final UsuariosRow? paciente;
  final String idDoctor;
  final String idUsuarioOperador;
  final VoidCallback onHorariosRecalculados;

  const AppointmentStudiesProceduresModal({
    super.key,
    required this.cita,
    required this.paciente,
    required this.idDoctor,
    required this.idUsuarioOperador,
    required this.onHorariosRecalculados,
  });

  static Future<void> show(
    BuildContext context, {
    required CitasRow cita,
    required UsuariosRow? paciente,
    required String idDoctor,
    required String idUsuarioOperador,
    required VoidCallback onHorariosRecalculados,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AppointmentStudiesProceduresModal(
        cita: cita,
        paciente: paciente,
        idDoctor: idDoctor,
        idUsuarioOperador: idUsuarioOperador,
        onHorariosRecalculados: onHorariosRecalculados,
      ),
    );
  }

  @override
  State<AppointmentStudiesProceduresModal> createState() =>
      _AppointmentStudiesProceduresModalState();
}

class _AppointmentStudiesProceduresModalState
    extends State<AppointmentStudiesProceduresModal> {
  List<DoctorEstudioConfig> _estudiosDisponibles = [];
  bool _cargandoEstudios = true;

  final List<ProcedimientoEstudioItem> _seleccionados = [];
  bool _recalculandoHorarios = false;
  bool _horariosYaRecalculados = false;
  int _totalMinutosAgregados = 0;

  @override
  void initState() {
    super.initState();
    _cargarEstudiosDelDoctor();
  }

  Future<void> _cargarEstudiosDelDoctor() async {
    final activos = await DoctorStudiesService.instance.obtenerEstudiosActivos(widget.idDoctor);
    final yaRegistrados = await MedicalExamService().obtenerExamenesPorCita(widget.cita.id);
    List<String> aplicadosGuardados = [];
    try {
      final prefs = await SharedPreferences.getInstance();
      aplicadosGuardados = prefs.getStringList('cita_estudios_aplicados_${widget.cita.id}') ?? [];
    } catch (_) {}

    if (mounted) {
      setState(() {
        _estudiosDisponibles = activos;
        for (final ex in yaRegistrados) {
          final tituloEx = (ex.titulo ?? ex.tipoExamen ?? '').trim();
          if (tituloEx.isEmpty) continue;
          final yaEnLista = _seleccionados.any(
            (item) => item.titulo.toLowerCase() == tituloEx.toLowerCase(),
          );
          if (!yaEnLista) {
            final matchConfig = activos.where((c) => c.titulo.toLowerCase() == tituloEx.toLowerCase()).toList();
            _seleccionados.add(ProcedimientoEstudioItem(
              titulo: matchConfig.isNotEmpty ? matchConfig.first.titulo : tituloEx,
              categoria: matchConfig.isNotEmpty ? matchConfig.first.categoria : (ex.tipoExamen ?? 'Estudio Médico'),
              duracionMinutos: matchConfig.isNotEmpty ? matchConfig.first.duracionMinutos : 0,
              subido: true,
              tiempoAplicado: true,
            ));
          }
        }
        for (final tituloAplicado in aplicadosGuardados) {
          final yaEnLista = _seleccionados.any(
            (item) => item.titulo.toLowerCase() == tituloAplicado.toLowerCase(),
          );
          if (!yaEnLista) {
            final matchConfig = activos.where((c) => c.titulo.toLowerCase() == tituloAplicado.toLowerCase()).toList();
            _seleccionados.add(ProcedimientoEstudioItem(
              titulo: matchConfig.isNotEmpty ? matchConfig.first.titulo : tituloAplicado,
              categoria: matchConfig.isNotEmpty ? matchConfig.first.categoria : 'Estudio Médico',
              duracionMinutos: matchConfig.isNotEmpty ? matchConfig.first.duracionMinutos : 0,
              subido: false,
              tiempoAplicado: true,
            ));
          }
        }
        _totalMinutosAgregados = _seleccionados
            .where((item) => !item.subido && !item.tiempoAplicado)
            .fold(0, (acc, item) => acc + item.duracionMinutos);
        _horariosYaRecalculados = _totalMinutosAgregados == 0 && _seleccionados.any((e) => e.tiempoAplicado);
        _cargandoEstudios = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final pacienteNombre = widget.paciente?.nombre ?? (isEs ? 'Paciente' : 'Patient');
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final greenFg = theme.isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    final amberFg = theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      padding: EdgeInsets.only(top: 20, left: 20, right: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
      decoration: BoxDecoration(color: theme.cardSurface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.22 : 0.12), borderRadius: BorderRadius.circular(10)),
                      child: Icon(Icons.biotech_rounded, color: accentBlue, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isEs ? 'Estudios y Procedimientos' : 'Studies & Procedures', style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.bold, color: theme.primaryText)),
                        Text('${isEs ? "Paciente" : "Patient"}: $pacienteNombre', style: TextStyle(fontSize: 12, color: accentBlue, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      tooltip: isEs ? 'Configurar mis estudios habituales' : 'Configure my usual studies',
                      icon: Icon(Icons.tune_rounded, color: accentBlue, size: 20),
                      onPressed: () async {
                        await DoctorStudiesConfigDialog.show(context, idDoctor: widget.idDoctor);
                        _cargarEstudiosDelDoctor();
                      },
                    ),
                    IconButton(icon: Icon(Icons.close_rounded, color: theme.secondaryText), onPressed: () => Navigator.pop(context)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    isEs ? 'Selecciona los estudios a realizar en esta consulta:' : 'Select studies to perform during this visit:',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: theme.primaryText),
                  ),
                ),
                InkWell(
                  onTap: () async {
                    await DoctorStudiesConfigDialog.show(context, idDoctor: widget.idDoctor);
                    _cargarEstudiosDelDoctor();
                  },
                  child: Text(isEs ? 'Editar lista' : 'Edit list', style: TextStyle(fontSize: 11.5, color: accentBlue, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_cargandoEstudios)
              const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _estudiosDisponibles.map((p) {
                  final String titulo = p.titulo;
                  final int minutos = p.duracionMinutos;
                  final IconData icono = p.icono ?? Icons.biotech_rounded;
                  final existente = _seleccionados.where((item) => item.titulo.toLowerCase() == titulo.toLowerCase()).toList();
                  final bool estaSeleccionado = existente.isNotEmpty;
                  final bool yaSubido = estaSeleccionado && existente.first.subido;
                  final bool yaBloqueado = yaSubido || (estaSeleccionado && existente.first.tiempoAplicado);

                  return FilterChip(
                    avatar: Icon(
                      yaBloqueado ? Icons.task_alt_rounded : icono,
                      size: 16,
                      color: yaBloqueado
                          ? greenFg
                          : (estaSeleccionado ? Colors.white : accentBlue),
                    ),
                    label: Text(
                      yaSubido
                          ? '$titulo (${isEs ? "Subido" : "Uploaded"})'
                          : (yaBloqueado ? '$titulo (${isEs ? "Ya agregado" : "Added"})' : '$titulo (+$minutos min)'),
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: estaSeleccionado ? FontWeight.bold : FontWeight.normal,
                      color: yaBloqueado
                          ? greenFg
                          : (estaSeleccionado ? Colors.white : theme.primaryText),
                    ),
                    selected: estaSeleccionado,
                    selectedColor: yaBloqueado
                        ? const Color(0xFF16A34A).withValues(alpha: theme.isDark ? 0.25 : 0.16)
                        : const Color(0xFF0284C7),
                    backgroundColor: theme.surfaceTint,
                    checkmarkColor: yaBloqueado ? greenFg : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    onSelected: yaBloqueado
                        ? null
                        : (bool selected) {
                            setState(() {
                              if (selected) {
                                if (!_seleccionados.any((item) => item.titulo.toLowerCase() == titulo.toLowerCase())) {
                                  _seleccionados.add(ProcedimientoEstudioItem(titulo: titulo, categoria: p.categoria, duracionMinutos: minutos));
                                }
                              } else {
                                _seleccionados.removeWhere((item) => item.titulo.toLowerCase() == titulo.toLowerCase());
                              }
                              _totalMinutosAgregados = _seleccionados
                                  .where((item) => !item.subido && !item.tiempoAplicado)
                                  .fold(0, (acc, item) => acc + item.duracionMinutos);
                              _horariosYaRecalculados = _totalMinutosAgregados == 0 && _seleccionados.any((e) => e.tiempoAplicado);
                            });
                          },
                  );
                }).toList(),
              ),

            const SizedBox(height: 16),

            if (_seleccionados.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: (_horariosYaRecalculados ? const Color(0xFF10B981) : const Color(0xFFF59E0B))
                      .withValues(alpha: theme.isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: (_horariosYaRecalculados ? const Color(0xFF10B981) : const Color(0xFFF59E0B))
                        .withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _horariosYaRecalculados ? Icons.check_circle_rounded : Icons.schedule_rounded,
                          color: _horariosYaRecalculados ? greenFg : amberFg,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _horariosYaRecalculados
                                ? (isEs
                                    ? '✅ Tiempo de estudios aplicados a la consulta y citas siguientes.'
                                    : '✅ Study time applied to this visit and subsequent appointments.')
                                : (isEs
                                    ? '⏱️ Tiempo extra por nuevos estudios: +$_totalMinutosAgregados min.'
                                    : '⏱️ Extra time for added studies: +$_totalMinutosAgregados min.'),
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: _horariosYaRecalculados ? greenFg : amberFg),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (!_horariosYaRecalculados && _totalMinutosAgregados > 0)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD97706),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: _recalculandoHorarios ? null : _ejecutarRecalculoCascada,
                          icon: _recalculandoHorarios
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.sync_rounded, size: 16),
                          label: Text(
                            isEs ? 'Recalcular y Desplazar Horarios Siguientes' : 'Recalculate & Shift Following Slots',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                isEs ? 'Subir Documentos / Resultados por Estudio:' : 'Upload Documents / Results per Study:',
                style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.bold, color: theme.primaryText),
              ),
              const SizedBox(height: 10),
              ..._seleccionados.map((item) => _buildCardSubidaEstudio(theme, isEs, item)),
            ],

            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.primaryText,
                  side: BorderSide(color: theme.borderColor),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => Navigator.pop(context),
                child: Text(isEs ? 'Cerrar Ventana' : 'Close Window', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _ejecutarRecalculoCascada() async {
    if (_totalMinutosAgregados <= 0) return;
    final isEs = context.isEs;
    setState(() => _recalculandoHorarios = true);

    try {
      final nuevos = _seleccionados.where((e) => !e.tiempoAplicado && !e.subido).toList();
      final nombres = nuevos.map((e) => e.titulo).toList();
      final desplazadas = await EmergencyAppointmentService().aplicarRetrasoPorProcedimiento(
        idDoctor: widget.idDoctor,
        idCitaActual: widget.cita.id,
        minutosExtra: _totalMinutosAgregados,
        nombresProcedimientos: nombres,
      );

      for (final item in nuevos) {
        item.tiempoAplicado = true;
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        final todosAplicados = _seleccionados
            .where((e) => e.tiempoAplicado)
            .map((e) => e.titulo)
            .toSet()
            .toList();
        await prefs.setStringList('cita_estudios_aplicados_${widget.cita.id}', todosAplicados);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _recalculandoHorarios = false;
          _totalMinutosAgregados = 0;
          _horariosYaRecalculados = true;
        });
        widget.onHorariosRecalculados();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs
                ? 'Se extendió la cita y se desplazaron $desplazadas cita(s) siguientes.'
                : 'Appointment extended and $desplazadas following appointment(s) shifted.'),
            backgroundColor: const Color(0xFF059669),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _recalculandoHorarios = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${isEs ? "Error al recalcular horarios" : "Error recalculating schedule"}: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Widget _buildCardSubidaEstudio(FlutterFlowTheme theme, bool isEs, ProcedimientoEstudioItem item) {
    final greenFg = theme.isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: item.subido
            ? const Color(0xFF16A34A).withValues(alpha: theme.isDark ? 0.16 : 0.08)
            : theme.surfaceTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.subido
              ? const Color(0xFF16A34A).withValues(alpha: 0.45)
              : theme.borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(item.subido ? Icons.task_alt_rounded : Icons.description_outlined, color: item.subido ? const Color(0xFF16A34A) : const Color(0xFF0284C7), size: 18),
                  const SizedBox(width: 8),
                  Text(item.titulo, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: theme.primaryText)),
                ],
              ),
              if (item.subido)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16A34A).withValues(alpha: theme.isDark ? 0.25 : 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(isEs ? 'Subido' : 'Uploaded', style: TextStyle(color: greenFg, fontSize: 10.5, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text('${isEs ? "Categoría" : "Category"}: ${item.categoria}', style: TextStyle(fontSize: 11, color: theme.secondaryText)),
          const SizedBox(height: 8),

          if (item.subido)
            Text(
              isEs ? '✅ Archivo registrado en la ficha del paciente.' : '✅ File saved to patient chart.',
              style: TextStyle(fontSize: 11, color: greenFg),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                    onPressed: () => _seleccionarArchivoParaEstudio(item),
                    icon: const Icon(Icons.attach_file_rounded, size: 15),
                    label: Text(item.archivo == null ? (isEs ? 'Adjuntar PDF / Foto' : 'Attach PDF / Photo') : item.archivo!.name, style: const TextStyle(fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                if (item.archivo != null) ...[
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                    onPressed: item.subiendo ? null : () => _subirDocumentoDeEstudio(item),
                    icon: item.subiendo
                        ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.cloud_upload_rounded, size: 15),
                    label: Text(isEs ? 'Subir' : 'Upload', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _seleccionarArchivoParaEstudio(ProcedimientoEstudioItem item) async {
    final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'webp'], withData: true);
    if (result != null && result.files.isNotEmpty && result.files.first.bytes != null) {
      setState(() => item.archivo = result.files.first);
    }
  }

  Future<void> _subirDocumentoDeEstudio(ProcedimientoEstudioItem item) async {
    if (widget.cita.idPaciente == null || item.archivo == null || item.archivo!.bytes == null) return;
    final isEs = context.isEs;
    setState(() => item.subiendo = true);

    try {
      final bytes = item.archivo!.bytes as Uint8List;
      await MedicalExamService().subirExamen(
        idPaciente: widget.cita.idPaciente!,
        subidoPorUsuarioId: widget.idUsuarioOperador,
        idDoctor: widget.idDoctor,
        idCita: widget.cita.id,
        titulo: item.titulo,
        tipoExamen: item.categoria,
        fileName: item.archivo!.name,
        fileBytes: bytes,
        notas: 'Estudio realizado durante la consulta médica presencial.',
        estadoInicial: 'por_revisar',
        compartirConPaciente: true,
      );

      if (mounted) {
        setState(() {
          item.subiendo = false;
          item.subido = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isEs
              ? '✅ ${item.titulo} guardado y subido correctamente.'
              : '✅ ${item.titulo} saved and uploaded successfully.'),
          backgroundColor: const Color(0xFF10B981),
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() => item.subiendo = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${isEs ? "Error subiendo documento" : "Error uploading document"}: $e'), backgroundColor: Colors.red));
      }
    }
  }
}
