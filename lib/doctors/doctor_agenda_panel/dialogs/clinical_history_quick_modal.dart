import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/clinical_history_service.dart';
import '../../../services/i18n_service.dart';
import 'schedule_control_dialog.dart';
import 'medical_print_preview_dialog.dart';
import '../../../services/gemini_ai_service.dart';
import '../../components/doctor_gemini_config_dialog.dart';

/// Modal para registrar órdenes, recetas, reposos médicos o ficha clínica,
/// con modos de llenado por formulario o texto completo en párrafos, y opción de impresión.
class ClinicalHistoryQuickModal extends StatefulWidget {
  final String idDoctor;
  final CitasRow cita;
  final UsuariosRow? paciente;
  final VoidCallback onConsultaFinalizada;
  final String tipoDocumentoInicial;

  const ClinicalHistoryQuickModal({
    super.key,
    required this.idDoctor,
    required this.cita,
    required this.paciente,
    required this.onConsultaFinalizada,
    this.tipoDocumentoInicial = 'receta',
  });

  static Future<void> show(
    BuildContext context, {
    required String idDoctor,
    required CitasRow cita,
    required UsuariosRow? paciente,
    required VoidCallback onConsultaFinalizada,
    String tipoDocumentoInicial = 'receta',
  }) {
    final theme = FlutterFlowTheme.of(context);
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => ClinicalHistoryQuickModal(
        idDoctor: idDoctor,
        cita: cita,
        paciente: paciente,
        onConsultaFinalizada: onConsultaFinalizada,
        tipoDocumentoInicial: tipoDocumentoInicial,
      ),
    );
  }

  @override
  State<ClinicalHistoryQuickModal> createState() =>
      _ClinicalHistoryQuickModalState();
}

class _ClinicalHistoryQuickModalState
    extends State<ClinicalHistoryQuickModal> {
  late String _tipoDocumento; // 'receta', 'orden', 'reposo', 'interconsulta'
  final _sintomasCtrl = TextEditingController();
  final _examenCtrl = TextEditingController();
  final _diagCtrl = TextEditingController();
  final _tratCtrl = TextEditingController();
  final _diasReposoCtrl = TextEditingController();
  final _medicamentosCtrl = TextEditingController();
  final _tiempoTratamientoCtrl = TextEditingController();
  final _resumenCompletoCtrl = TextEditingController();
  bool _modoResumen = false;
  String? _plantillaSeleccionada;
  DateTime? _fechaValidez;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _tipoDocumento = widget.tipoDocumentoInicial;
  }

  @override
  void dispose() {
    _sintomasCtrl.dispose();
    _examenCtrl.dispose();
    _diagCtrl.dispose();
    _tratCtrl.dispose();
    _diasReposoCtrl.dispose();
    _medicamentosCtrl.dispose();
    _tiempoTratamientoCtrl.dispose();
    _resumenCompletoCtrl.dispose();
    super.dispose();
  }

  String _tituloSegunTipo(bool isEs) {
    switch (_tipoDocumento) {
      case 'orden':
        return isEs ? 'Orden Médica (Estudios / Lab)' : 'Medical Order (Labs / Imaging)';
      case 'reposo':
        return isEs ? 'Reposo Médico / Permiso' : 'Medical Sick Leave';
      case 'interconsulta':
        return isEs ? 'Interconsulta / Derivación' : 'Specialist Referral';
      case 'receta':
      default:
        return isEs ? 'Receta Médica y Ficha' : 'Medical Prescription & Note';
    }
  }

  Future<void> _procesarGuardado({required bool conImpresion}) async {
    if (widget.cita.idPaciente == null) return;
    final isEs = context.isEs;
    final tituloDoc = _tituloSegunTipo(isEs);
    setState(() => _isSaving = true);
    try {
      final String sintomasFinal, examenFinal, diagFinal, tratFinal, contenidoParaImprimir;
      if (_modoResumen) {
        final resTexto = _resumenCompletoCtrl.text.trim();
        contenidoParaImprimir = resTexto;
        sintomasFinal = resTexto;
        examenFinal = isEs ? 'Registrado en texto completo' : 'Recorded in full text';
        diagFinal = resTexto.isNotEmpty ? resTexto.split('\n').first : (widget.cita.motivo ?? tituloDoc);
        tratFinal = resTexto;
      } else {
        sintomasFinal = _sintomasCtrl.text.trim();
        examenFinal = _examenCtrl.text.trim();
        diagFinal = _diagCtrl.text.trim().isNotEmpty ? _diagCtrl.text.trim() : (widget.cita.motivo ?? (isEs ? 'Consulta Médica' : 'Medical Visit'));
        final meds = _medicamentosCtrl.text.trim(), dur = _tiempoTratamientoCtrl.text.trim(), rec = _tratCtrl.text.trim();
        tratFinal = [if (meds.isNotEmpty) 'Medicamentos: $meds', if (dur.isNotEmpty) 'Duración: $dur', if (rec.isNotEmpty) 'Indicaciones: $rec'].join(' | ');
        contenidoParaImprimir = [if (sintomasFinal.isNotEmpty) 'Motivo / Cuadro: $sintomasFinal', if (meds.isNotEmpty) 'Medicamentos: $meds (Tiempo: $dur)', if (rec.isNotEmpty) 'Indicaciones: $rec'].join('\n\n');
      }

      await ClinicalHistoryService().guardarHistoriaClinica(
        idPaciente: widget.cita.idPaciente!, idDoctor: widget.idDoctor, idCita: widget.cita.id,
        motivoConsulta: widget.cita.motivo ?? tituloDoc, sintomas: sintomasFinal, examenFisico: examenFinal,
        diagnostico: diagFinal, tratamiento: tratFinal, idPlantilla: _plantillaSeleccionada,
        datosAdicionalesJson: {
          'tipo_documento': _tipoDocumento, 'dias_reposo': _diasReposoCtrl.text.trim(),
          'medicamentos': _medicamentosCtrl.text.trim(), 'tiempo_tratamiento': _tiempoTratamientoCtrl.text.trim(),
          if (_fechaValidez != null) 'valido_hasta': _fechaValidez!.toIso8601String(),
        },
      );

      await CitasTable().update(
        data: {'estado': 'completada'},
        matchingRows: (q) => q.eq('id', widget.cita.id),
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isEs ? '✅ $tituloDoc guardado con éxito.' : '✅ $tituloDoc saved successfully.'),
          backgroundColor: Colors.teal,
        ));
        widget.onConsultaFinalizada();
        if (conImpresion) {
          MedicalPrintPreviewDialog.show(
            context, tituloDocumento: tituloDoc, doctorNombre: 'Dr. Médico Tratante', doctorEspecialidad: 'Medicina General',
            pacienteNombre: widget.paciente?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
            pacienteIdentificacion: widget.paciente?.data['rut']?.toString() ?? widget.paciente?.data['cedula']?.toString(),
            diagnostico: diagFinal, contenidoPrincipal: contenidoParaImprimir.isEmpty ? 'Emisión de $tituloDoc autorizada.' : contenidoParaImprimir,
            medicamentos: _medicamentosCtrl.text.trim().isNotEmpty ? _medicamentosCtrl.text.trim() : null,
            tiempoTratamiento: _tiempoTratamientoCtrl.text.trim().isNotEmpty ? _tiempoTratamientoCtrl.text.trim() : null,
            diasReposo: _tipoDocumento == 'reposo' ? _diasReposoCtrl.text.trim() : null,
            indicacionesAdicionales: _tratCtrl.text.trim().isNotEmpty ? _tratCtrl.text.trim() : null,
            fechaValidez: _fechaValidez,
          );
        } else {
          ScheduleControlDialog.show(context, idDoctor: widget.idDoctor, cita: widget.cita, paciente: widget.paciente, onControlAgendado: widget.onConsultaFinalizada);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${isEs ? "Error al guardar documento" : "Error saving document"}: $e'),
          backgroundColor: Colors.redAccent,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final tituloDoc = _tituloSegunTipo(isEs);
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final amberFg = theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        top: 16,
        left: 20,
        right: 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera del modal
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    tituloDoc,
                    style: GoogleFonts.plusJakartaSans(fontSize: 16.5, fontWeight: FontWeight.bold, color: theme.primaryText),
                  ),
                ),
                _buildIaButton(theme, isEs),
                const SizedBox(width: 4),
                IconButton(icon: Icon(Icons.close, color: theme.secondaryText), onPressed: () => Navigator.pop(context)),
              ],
            ),
            Text(
              '${isEs ? "Paciente" : "Patient"}: ${widget.paciente?.nombre ?? (isEs ? "Paciente" : "Patient")}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: accentBlue,
              ),
            ),
            const SizedBox(height: 12),

            // Selector del tipo de documento médico
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildDocTypeChip(theme, 'receta', Icons.description_rounded, isEs ? 'Receta / Ficha' : 'Prescription'),
                  const SizedBox(width: 6),
                  _buildDocTypeChip(theme, 'orden', Icons.science_rounded, isEs ? 'Orden Médica' : 'Medical Order'),
                  const SizedBox(width: 6),
                  _buildDocTypeChip(theme, 'reposo', Icons.hotel_rounded, isEs ? 'Reposo / Permiso' : 'Sick Leave'),
                  const SizedBox(width: 6),
                  _buildDocTypeChip(theme, 'interconsulta', Icons.alt_route_rounded, isEs ? 'Interconsulta' : 'Referral'),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Selector de modo de ingreso (Formulario o Texto Completo)
            Container(
              decoration: BoxDecoration(
                color: theme.surfaceTint,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.borderColor),
              ),
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  _buildTabOption(theme, isEs ? 'Formulario' : 'Form', !_modoResumen, () => setState(() => _modoResumen = false)),
                  _buildTabOption(theme, isEs ? 'Texto Completo' : 'Free Text', _modoResumen, () => setState(() => _modoResumen = true)),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Contenido dinámico según el modo
            if (!_modoResumen) ...[
              if (_tipoDocumento == 'reposo') ...[
                TextField(
                  controller: _diasReposoCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: isEs ? 'Días de Reposo / Permiso' : 'Days of Sick Leave',
                    hintText: isEs ? 'Ej: 3' : 'E.g. 3',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _sintomasCtrl, maxLines: 2,
                decoration: InputDecoration(
                  labelText: _tipoDocumento == 'orden'
                      ? (isEs ? 'Estudios Solicitados (Laboratorio / Imágenes)' : 'Requested Studies (Lab / Imaging)')
                      : (_tipoDocumento == 'interconsulta'
                          ? (isEs ? 'Especialidad y Destino' : 'Specialty & Destination')
                          : (isEs ? 'Motivo y Síntomas' : 'Chief Complaint & Symptoms')),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _diagCtrl, maxLines: 2,
                decoration: InputDecoration(
                  labelText: _tipoDocumento == 'reposo'
                      ? (isEs ? 'Diagnóstico que Justifica el Reposo' : 'Diagnosis Supporting Leave')
                      : (isEs ? 'Diagnóstico Clínico' : 'Clinical Diagnosis'),
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_tipoDocumento == 'receta') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _medicamentosCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isEs ? 'Medicamentos Prescritos (Nombre y Dosis)' : 'Prescribed Medications (Name & Dose)',
                    hintText: isEs ? 'Ej: Amoxicilina 875mg cada 12h' : 'E.g. Amoxicillin 875mg every 12h',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _tiempoTratamientoCtrl,
                  decoration: InputDecoration(
                    labelText: isEs ? 'Por cuánto tiempo (Duración)' : 'Duration',
                    hintText: isEs ? 'Ej: 7 días, 10 días' : 'E.g. 7 days, 10 days',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _tratCtrl, maxLines: 2,
                decoration: InputDecoration(
                  labelText: _tipoDocumento == 'orden'
                      ? (isEs ? 'Indicaciones para el Laboratorio' : 'Instructions for Lab')
                      : (_tipoDocumento == 'reposo'
                          ? (isEs ? 'Recomendaciones durante el Reposo' : 'Rest Recommendations')
                          : (isEs ? 'Indicaciones Adicionales / Pautas' : 'Additional Instructions')),
                  border: const OutlineInputBorder(),
                ),
              ),
            ] else ...[
              TextField(
                controller: _resumenCompletoCtrl, maxLines: 6,
                decoration: InputDecoration(
                  labelText: '${isEs ? "Redacción de" : "Draft"} $tituloDoc',
                  hintText: isEs ? 'Escriba las indicaciones, diagnósticos y prescripciones...' : 'Write instructions, diagnoses, and prescriptions...',
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_tipoDocumento == 'receta') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(flex: 3, child: TextField(controller: _medicamentosCtrl, decoration: InputDecoration(labelText: isEs ? 'Medicamento(s) prescrito(s)' : 'Prescribed medication(s)', border: const OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(flex: 2, child: TextField(controller: _tiempoTratamientoCtrl, decoration: InputDecoration(labelText: isEs ? 'Por cuánto tiempo' : 'Duration', border: const OutlineInputBorder(), isDense: true))),
                  ],
                ),
              ],
            ],
            const SizedBox(height: 12),
            // Validez / Fecha de caducidad opcional (Tarea 3.5)
            Row(
              children: [
                Icon(Icons.event_available_outlined, size: 16, color: amberFg),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _fechaValidez != null
                        ? '${isEs ? "Válido hasta" : "Valid until"}: ${DateFormat('dd/MM/yyyy').format(_fechaValidez!)}'
                        : (isEs ? 'Vigencia / Válido hasta (Opcional): Sin vencimiento' : 'Expiration / Valid until (Optional): No expiration'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.primaryText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(isEs ? 'Sin vencimiento' : 'No expiry', style: const TextStyle(fontSize: 11)),
                  selected: _fechaValidez == null,
                  onSelected: (_) => setState(() => _fechaValidez = null),
                ),
                ChoiceChip(
                  label: Text(isEs ? '7 días' : '7 days', style: const TextStyle(fontSize: 11)),
                  selected: _fechaValidez != null &&
                      _fechaValidez!.difference(DateTime.now()).inDays.abs() <= 7 &&
                      _fechaValidez!.difference(DateTime.now()).inDays >= 5,
                  onSelected: (_) => setState(
                      () => _fechaValidez = DateTime.now().add(const Duration(days: 7))),
                ),
                ChoiceChip(
                  label: Text(isEs ? '15 días' : '15 days', style: const TextStyle(fontSize: 11)),
                  selected: _fechaValidez != null &&
                      _fechaValidez!.difference(DateTime.now()).inDays >= 13 &&
                      _fechaValidez!.difference(DateTime.now()).inDays <= 16,
                  onSelected: (_) => setState(
                      () => _fechaValidez = DateTime.now().add(const Duration(days: 15))),
                ),
                ChoiceChip(
                  label: Text(isEs ? '30 días' : '30 days', style: const TextStyle(fontSize: 11)),
                  selected: _fechaValidez != null &&
                      _fechaValidez!.difference(DateTime.now()).inDays >= 28 &&
                      _fechaValidez!.difference(DateTime.now()).inDays <= 31,
                  onSelected: (_) => setState(
                      () => _fechaValidez = DateTime.now().add(const Duration(days: 30))),
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_rounded, size: 13),
                  label: Text(isEs ? 'Elegir fecha' : 'Pick date', style: const TextStyle(fontSize: 11)),
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _fechaValidez ?? now.add(const Duration(days: 15)),
                      firstDate: now,
                      lastDate: now.add(const Duration(days: 365 * 2)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _fechaValidez = picked);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Botones de acción: Guardar y Guardar e Imprimir
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.primaryText,
                        side: BorderSide(color: theme.borderColor),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: _isSaving ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined, size: 18),
                      label: Text(isEs ? 'Solo Guardar' : 'Save Only', style: const TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: _isSaving ? null : () => _procesarGuardado(conImpresion: false),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      icon: const Icon(Icons.print_rounded, size: 18),
                      label: Text(isEs ? 'Guardar e Imprimir' : 'Save & Print', style: const TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: _isSaving ? null : () => _procesarGuardado(conImpresion: true),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildTabOption(FlutterFlowTheme theme, String text, bool active, VoidCallback onTap) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: active ? const Color(0xFF0284C7) : Colors.transparent, borderRadius: BorderRadius.circular(8)),
            alignment: Alignment.center,
            child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: active ? Colors.white : theme.secondaryText)),
          ),
        ),
      );

  Widget _buildDocTypeChip(FlutterFlowTheme theme, String tipo, IconData icon, String label) {
    final isSelected = _tipoDocumento == tipo;
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    return ChoiceChip(
      selected: isSelected,
      selectedColor: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.25 : 0.15),
      backgroundColor: theme.surfaceTint,
      avatar: Icon(icon, size: 15, color: isSelected ? accentBlue : theme.secondaryText),
      label: Text(label, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, color: isSelected ? accentBlue : theme.primaryText)),
      onSelected: (val) {
        if (val) setState(() => _tipoDocumento = tipo);
      },
    );
  }

  Widget _buildIaButton(FlutterFlowTheme theme, bool isEs) {
    final hasKey = GeminiAiService.instance.hasKey;
    final indigoFg = theme.isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5);
    return InkWell(
      onTap: () async {
        if (!hasKey) {
          final res = await DoctorGeminiConfigDialog.show(context);
          if (res == true && mounted) setState(() {});
          return;
        }
        _mostrarOpcionesIa(isEs);
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: hasKey
              ? const Color(0xFF4F46E5).withValues(alpha: theme.isDark ? 0.22 : 0.1)
              : theme.surfaceTint,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: hasKey ? const Color(0xFF818CF8) : theme.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_rounded, size: 13, color: hasKey ? indigoFg : theme.secondaryText),
            const SizedBox(width: 4),
            Text(hasKey ? (isEs ? 'IA Gemini' : 'Gemini AI') : (isEs ? 'IA Apagada' : 'AI Off'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: hasKey ? indigoFg : theme.secondaryText)),
          ],
        ),
      ),
    );
  }

  void _mostrarOpcionesIa(bool isEs) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: Color(0xFF4F46E5)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${isEs ? "Asistente IA" : "AI Assistant"} (${GeminiAiService.instance.activeModelDisplay})',
                    style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, fontSize: 14.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ListTile(
              dense: true,
              leading: const Icon(Icons.edit_note_rounded, color: Color(0xFF0284C7)),
              title: Text(isEs ? 'Redactar Resumen Clínico con IA' : 'Draft Clinical Summary with AI', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _generarResumenIa();
              },
            ),
            if (_tipoDocumento == 'receta')
              ListTile(
                dense: true,
                leading: const Icon(Icons.medication_rounded, color: Color(0xFF16A34A)),
                title: Text(isEs ? 'Sugerir Medicamentos con IA' : 'Suggest Medications with AI', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _sugerirTratamientoIa();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _generarResumenIa() async {
    final isEs = context.isEs;
    final diag = _diagCtrl.text.trim().isNotEmpty ? _diagCtrl.text.trim() : (widget.cita.motivo ?? 'Consulta Médica');
    final sint = _sintomasCtrl.text.trim().isNotEmpty ? _sintomasCtrl.text.trim() : 'Paciente en consulta';
    setState(() => _isSaving = true);
    final res = await GeminiAiService.instance.generateClinicalSummary(
      sintomas: sint,
      diagnostico: diag,
      examen: _examenCtrl.text.trim(),
      patientName: widget.paciente?.nombre,
      patientCedula: widget.paciente?.cedula,
      patientPhone: widget.paciente?.telefono,
      patientEmail: widget.paciente?.email,
    );
    if (mounted) {
      setState(() => _isSaving = false);
      if (res != null && res.isNotEmpty) {
        if (_modoResumen) {
          _resumenCompletoCtrl.text = res;
        } else {
          _tratCtrl.text = res;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs
                ? '✨ Resumen generado con ${GeminiAiService.instance.activeModel}.'
                : '✨ Summary generated with ${GeminiAiService.instance.activeModel}.'),
            backgroundColor: const Color(0xFF4F46E5),
          ),
        );
      }
    }
  }

  Future<void> _sugerirTratamientoIa() async {
    final isEs = context.isEs;
    final diag = _diagCtrl.text.trim().isNotEmpty ? _diagCtrl.text.trim() : (widget.cita.motivo ?? 'Consulta Médica');
    final sint = _sintomasCtrl.text.trim().isNotEmpty ? _sintomasCtrl.text.trim() : 'Malestar general';
    setState(() => _isSaving = true);
    final sug = await GeminiAiService.instance.suggestPrescription(
      diagnostico: diag,
      sintomas: sint,
      patientName: widget.paciente?.nombre,
      patientCedula: widget.paciente?.cedula,
      patientPhone: widget.paciente?.telefono,
      patientEmail: widget.paciente?.email,
    );
    if (mounted) {
      setState(() => _isSaving = false);
      if (sug != null) {
        if (sug['medicamentos']!.isNotEmpty) _medicamentosCtrl.text = sug['medicamentos']!;
        if (sug['duracion']!.isNotEmpty) _tiempoTratamientoCtrl.text = sug['duracion']!;
        if (sug['indicaciones']!.isNotEmpty && _tratCtrl.text.isEmpty) _tratCtrl.text = sug['indicaciones']!;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isEs ? '✨ Sugerencia farmacológica aplicada.' : '✨ Medication suggestion applied.'),
          backgroundColor: const Color(0xFF16A34A),
        ));
      }
    }
  }
}
