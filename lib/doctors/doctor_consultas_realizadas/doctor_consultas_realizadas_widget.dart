import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/doctor_consultation_draft_service.dart';
import '../../services/i18n_service.dart';
import '../../services/venezuela_locations.dart';
import '../doctor_consultation/doctor_consultation_workspace_widget.dart';
import '../doctor_agenda_panel/dialogs/medical_print_preview_dialog.dart';

/// Página de consultas médicas atendidas y borradores pendientes de finalizar.
/// Permite al doctor acceder rápidamente a cualquier consulta que dejó a medias
/// y consultar todo el historial de atenciones clínicas realizadas.
class DoctorConsultasRealizadasWidget extends StatefulWidget {
  static const String routeName = 'DoctorConsultasRealizadas';
  static const String routePath = '/doctorConsultasRealizadas';

  final String idDoctor;

  const DoctorConsultasRealizadasWidget({
    super.key,
    required this.idDoctor,
  });

  static Future<void> open(BuildContext context, {required String idDoctor}) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => DoctorConsultasRealizadasWidget(idDoctor: idDoctor),
      ),
    );
  }

  @override
  State<DoctorConsultasRealizadasWidget> createState() =>
      _DoctorConsultasRealizadasWidgetState();
}

class _DoctorConsultasRealizadasWidgetState
    extends State<DoctorConsultasRealizadasWidget> {
  final _searchCtrl = TextEditingController();
  bool _isLoading = true;
  String _filtroActivo = 'todos'; // 'todos', 'borradores', 'completadas'

  List<CitasRow> _citasBorradores = [];
  List<CitasRow> _citasRealizadas = [];
  final Map<String, UsuariosRow> _pacientesMap = {};

  @override
  void initState() {
    super.initState();
    _cargarConsultas();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarConsultas() async {
    setState(() => _isLoading = true);
    try {
      final docClient = DualDatabaseConfig.instance.doctorClient;

      // 1. Cargar citas en borrador o en_consulta
      final borradoresData = await docClient
          .from('citas')
          .select()
          .eq('id_doctor', widget.idDoctor)
          .or('es_borrador.eq.true,estado.eq.en_consulta')
          .order('fecha_hora', ascending: false);

      // 2. Cargar citas completadas / atendidas
      final realizadasData = await docClient
          .from('citas')
          .select()
          .eq('id_doctor', widget.idDoctor)
          .inFilter('estado', ['atendida', 'completada'])
          .order('fecha_hora', ascending: false)
          .limit(100);

      final List<CitasRow> borradores = [];
      final List<CitasRow> realizadas = [];
      final Set<String> pacienteIds = {};

      for (final m in borradoresData) {
        final c = CitasRow(m);
        borradores.add(c);
        if (c.idPaciente != null) pacienteIds.add(c.idPaciente!);
      }

      for (final m in realizadasData) {
        final c = CitasRow(m);
        realizadas.add(c);
        if (c.idPaciente != null) pacienteIds.add(c.idPaciente!);
      }

      // 3. Cargar datos de pacientes asociados (incluyendo pacientes manuales no registrados en usuarios)
      if (pacienteIds.isNotEmpty) {
        final idsList = pacienteIds.toList();
        try {
          final pacsData = await docClient
              .from('pacientes')
              .select('id, nombre, cedula, telefono, ciudad_origen')
              .inFilter('id', idsList);
          for (final p in pacsData) {
            final row = UsuariosRow(Map<String, dynamic>.from(p));
            _pacientesMap[row.id] = row;
          }
        } catch (_) {}
        try {
          final usersData = await docClient
              .from('usuarios')
              .select('id, nombre, cedula, telefono, ciudad_origen, foto_url')
              .inFilter('id', idsList);
          for (final u in usersData) {
            final row = UsuariosRow(Map<String, dynamic>.from(u));
            final prev = _pacientesMap[row.id];
            if (prev == null || (prev.nombre?.trim().isEmpty ?? true)) {
              _pacientesMap[row.id] = row;
            }
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _citasBorradores = borradores;
          _citasRealizadas = realizadas;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error cargando consultas realizadas: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _abrirWorkspaceConsulta(CitasRow cita) {
    final pac = _pacientesMap[cita.idPaciente];
    DoctorConsultationWorkspaceWidget.open(
      context,
      idDoctor: widget.idDoctor,
      cita: cita,
      paciente: pac,
      onConsultaFinalizada: _cargarConsultas,
    );
  }

  Future<void> _descartarBorrador(CitasRow cita) async {
    final isEs = I18nService.instance.isSpanish;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEs ? 'Descartar Borrador' : 'Discard Draft', style: GoogleFonts.mooli(fontWeight: FontWeight.bold)),
        content: Text(
          isEs
              ? '¿Estás seguro de descartar este borrador? Los datos no guardados se perderán y la cita volverá a su estado programado.'
              : 'Are you sure you want to discard this draft? Unsaved data will be lost and the appointment will return to scheduled status.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(isEs ? 'Cancelar' : 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isEs ? 'Descartar' : 'Discard'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    await DoctorConsultationDraftService.instance.limpiarBorrador(cita.id);
    await DualDatabaseConfig.instance.doctorClient.from('citas').update({
      'estado': 'confirmada',
      'es_borrador': false,
      'borrador_consulta': null,
    }).eq('id', cita.id);

    _cargarConsultas();
  }

  List<CitasRow> _filtrarCitas(List<CitasRow> lista) {
    final query = VenezuelaLocations.normalize(_searchCtrl.text);
    if (query.isEmpty) return lista;
    return lista.where((c) {
      final pac = _pacientesMap[c.idPaciente];
      final nombre = VenezuelaLocations.normalize(pac?.nombre ?? '');
      final cedula = VenezuelaLocations.normalize(pac?.cedula ?? '');
      final motivo = VenezuelaLocations.normalize(c.motivo ?? '');
      final notas = VenezuelaLocations.normalize(c.notasMedicas ?? '');
      return nombre.contains(query) || cedula.contains(query) || motivo.contains(query) || notas.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isEs = context.isEs;
    final locale = context.dateLocale;
    final theme = FlutterFlowTheme.of(context);
    final borradoresFiltrados = _filtrarCitas(_citasBorradores);
    final realizadasFiltradas = _filtrarCitas(_citasRealizadas);
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: canPop
          ? AppBar(
              backgroundColor: theme.secondaryBackground,
              foregroundColor: theme.primaryText,
              elevation: 0.5,
              title: Text(
                isEs ? 'Consultas Médicas & Borradores' : 'Medical Consultations & Drafts',
                style: GoogleFonts.mooli(color: theme.primaryText, fontWeight: FontWeight.bold, fontSize: 17),
              ),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildHeaderFiltros(isEs, theme),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _cargarConsultas,
                    child: ListView(
                      padding: const EdgeInsets.all(18),
                      children: [
                        if (_filtroActivo != 'completadas' && borradoresFiltrados.isNotEmpty) ...[
                          _buildSeccionBorradores(borradoresFiltrados, isEs, locale, theme),
                          const SizedBox(height: 22),
                        ],
                        if (_filtroActivo != 'borradores') ...[
                          _buildSeccionRealizadas(realizadasFiltradas, isEs, locale, theme),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHeaderFiltros(bool isEs, FlutterFlowTheme theme) {
    final total = _citasBorradores.length + _citasRealizadas.length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: theme.secondaryBackground,
        border: Border(bottom: BorderSide(color: theme.borderColor)),
      ),
      child: Column(
        children: [
          TextField(
            controller: _searchCtrl,
            style: TextStyle(color: theme.primaryText),
            decoration: InputDecoration(
              hintText: isEs ? 'Buscar por paciente, cédula o diagnóstico...' : 'Search by patient, ID or diagnosis...',
              hintStyle: TextStyle(color: theme.secondaryText),
              prefixIcon: Icon(Icons.search_rounded, size: 20, color: theme.secondaryText),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: theme.borderColor)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: theme.borderColor)),
              filled: true,
              fillColor: theme.surfaceTint,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFiltroChip('todos', isEs ? 'Todos ($total)' : 'All ($total)', theme),
                const SizedBox(width: 8),
                _buildFiltroChip('borradores', '📝 ${isEs ? "Borradores" : "Drafts"} (${_citasBorradores.length})', theme),
                const SizedBox(width: 8),
                _buildFiltroChip('completadas', '✅ ${isEs ? "Realizadas" : "Completed"} (${_citasRealizadas.length})', theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFiltroChip(String key, String label, FlutterFlowTheme theme) {
    final isSel = _filtroActivo == key;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 12, fontWeight: isSel ? FontWeight.bold : FontWeight.normal, color: isSel ? Colors.white : theme.primaryText)),
      selected: isSel,
      selectedColor: const Color(0xFF0284C7),
      backgroundColor: theme.surfaceTint,
      onSelected: (_) => setState(() => _filtroActivo = key),
    );
  }

  Widget _buildSeccionBorradores(List<CitasRow> lista, bool isEs, String locale, FlutterFlowTheme theme) {
    final amberFg = theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.edit_note_rounded, color: amberFg, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isEs ? 'Consultas en Borrador / En Curso (${lista.length})' : 'Draft / In-Progress Consultations (${lista.length})',
                style: GoogleFonts.mooli(fontSize: 15, fontWeight: FontWeight.bold, color: amberFg),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Column(
          children: lista.map((c) => _buildCardBorrador(c, isEs, locale, theme)).toList(),
        ),
      ],
    );
  }

  Widget _buildCardBorrador(CitasRow c, bool isEs, String locale, FlutterFlowTheme theme) {
    final pac = _pacientesMap[c.idPaciente];
    final nombre = pac?.nombre ?? (isEs ? 'Paciente' : 'Patient');
    final fechaStr = c.fechaHora != null ? DateFormat('dd/MM/yyyy - hh:mm a', locale).format(c.fechaHora!) : (isEs ? 'Fecha' : 'Date');
    final amberFg = theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFD97706).withValues(alpha: theme.isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.45)),
        boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.05), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFD97706).withValues(alpha: theme.isDark ? 0.25 : 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.pending_actions_rounded, color: amberFg, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(nombre, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: theme.primaryText))),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: theme.isDark ? 0.28 : 0.20),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        isEs ? 'Borrador activo' : 'Active draft',
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: amberFg),
                      ),
                    ),
                  ],
                ),
                Text(
                  isEs
                      ? 'Cita: $fechaStr | Motivo: ${c.motivo ?? "Consulta"}'
                      : 'Appt: $fechaStr | Reason: ${c.motivo ?? "Consultation"}',
                  style: TextStyle(fontSize: 11.5, color: theme.secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
            icon: const Icon(Icons.play_arrow_rounded, size: 16),
            label: Text(isEs ? 'Continuar' : 'Resume', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            onPressed: () => _abrirWorkspaceConsulta(c),
          ),
          IconButton(
            tooltip: isEs ? 'Descartar borrador' : 'Discard draft',
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
            onPressed: () => _descartarBorrador(c),
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionRealizadas(List<CitasRow> lista, bool isEs, String locale, FlutterFlowTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isEs ? 'Historial de Consultas Realizadas (${lista.length})' : 'Completed Consultations (${lista.length})',
                style: GoogleFonts.mooli(fontSize: 15, fontWeight: FontWeight.bold, color: theme.primaryText),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (lista.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: theme.cardSurface, borderRadius: BorderRadius.circular(12), border: Border.all(color: theme.borderColor)),
            child: Center(child: Text(isEs ? 'No se encontraron consultas realizadas.' : 'No completed consultations found.', style: TextStyle(color: theme.secondaryText))),
          )
        else
          Column(
            children: lista.map((c) => _buildCardRealizada(c, isEs, locale, theme)).toList(),
          ),
      ],
    );
  }

  Future<void> _reimprimirRecipeReal(
    CitasRow c,
    UsuariosRow? pac,
    String fechaStr,
  ) async {
    final docClient = DualDatabaseConfig.instance.doctorClient;
    Map<String, dynamic>? historiaMap;
    try {
      final res = await docClient
          .from('historias_clinicas')
          .select()
          .eq('id_cita', c.id)
          .order('created_at', ascending: false)
          .limit(1);
      if (res.isNotEmpty) {
        historiaMap = Map<String, dynamic>.from(res.first);
      } else if (c.idPaciente != null && c.idPaciente!.isNotEmpty) {
        final fallback = await docClient
            .from('historias_clinicas')
            .select()
            .eq('id_paciente', c.idPaciente!)
            .eq('id_doctor', widget.idDoctor)
            .order('created_at', ascending: false)
            .limit(1);
        if (fallback.isNotEmpty) {
          historiaMap = Map<String, dynamic>.from(fallback.first);
        }
      }
    } catch (e) {
      debugPrint('Nota consultando historia clínica para reimpresión: $e');
    }

    if (!mounted) return;

    final nombre = pac?.nombre ?? 'Paciente';
    final datosExtra = (historiaMap?['datos_historia_json'] is Map)
        ? Map<String, dynamic>.from(historiaMap!['datos_historia_json'] as Map)
        : <String, dynamic>{};

    final tipoDoc = datosExtra['tipo_documento']?.toString() ?? 'receta';
    String tituloDoc = 'Receta Médica y Plan de Tratamiento';
    if (tipoDoc == 'orden') {
      tituloDoc = 'Orden Médica (Estudios / Laboratorio)';
    } else if (tipoDoc == 'reposo') {
      tituloDoc = 'Reposo Médico / Constancia';
    } else if (tipoDoc == 'interconsulta') {
      tituloDoc = 'Interconsulta / Derivación Médica';
    }

    final diagHistoria = historiaMap?['diagnostico']?.toString().trim();
    final tratHistoria = historiaMap?['tratamiento']?.toString().trim();
    final medsHistoria = datosExtra['medicamentos']?.toString().trim();
    final tiempoTrat = datosExtra['tiempo_tratamiento']?.toString().trim();
    final diasReposo = datosExtra['dias_reposo']?.toString().trim();
    final validoHastaRaw = datosExtra['valido_hasta']?.toString().trim();
    final fechaValidez = (validoHastaRaw != null && validoHastaRaw.isNotEmpty)
        ? DateTime.tryParse(validoHastaRaw)?.toLocal()
        : null;
    final notasLimpias = (c.notasMedicas != null && !c.notasMedicas!.trim().startsWith('{'))
        ? c.notasMedicas!.trim()
        : null;

    final diagnosticoFinal = (diagHistoria != null && diagHistoria.isNotEmpty)
        ? diagHistoria
        : (notasLimpias ?? c.motivo ?? 'Consulta Médica');

    final contenidoFinal = (tratHistoria != null && tratHistoria.isNotEmpty)
        ? tratHistoria
        : (notasLimpias != null && notasLimpias.isNotEmpty
            ? 'Tratamiento documentado en consulta del $fechaStr:\n$notasLimpias'
            : 'Consulta médica documentada el $fechaStr.');

    await MedicalPrintPreviewDialog.show(
      context,
      tituloDocumento: tituloDoc,
      doctorNombre: 'Doctor',
      pacienteNombre: nombre,
      pacienteIdentificacion: pac?.cedula,
      diagnostico: diagnosticoFinal,
      contenidoPrincipal: contenidoFinal,
      medicamentos: (medsHistoria != null && medsHistoria.isNotEmpty)
          ? medsHistoria
          : ((tratHistoria != null && tratHistoria.isNotEmpty) ? tratHistoria : null),
      tiempoTratamiento: (tiempoTrat != null && tiempoTrat.isNotEmpty) ? tiempoTrat : null,
      diasReposo: (diasReposo != null && diasReposo.isNotEmpty) ? diasReposo : null,
      fecha: c.fechaHora ?? DateTime.now(),
      fechaValidez: fechaValidez,
    );
  }

  Widget _buildCardRealizada(CitasRow c, bool isEs, String locale, FlutterFlowTheme theme) {
    final pac = _pacientesMap[c.idPaciente];
    final nombre = pac?.nombre ?? (isEs ? 'Paciente' : 'Patient');
    final fechaStr = c.fechaHora != null ? DateFormat('dd/MM/yyyy - hh:mm a', locale).format(c.fechaHora!) : (isEs ? 'Fecha' : 'Date');
    final notasPreview = (c.notasMedicas != null && !c.notasMedicas!.trim().startsWith('{'))
        ? c.notasMedicas!.trim()
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: const Color(0xFF16A34A).withValues(alpha: theme.isDark ? 0.22 : 0.14),
            child: Icon(Icons.check_rounded, color: theme.isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: theme.primaryText)),
                Text(isEs ? 'Atendido: $fechaStr' : 'Completed: $fechaStr', style: TextStyle(fontSize: 11, color: theme.secondaryText)),
                if (notasPreview != null && notasPreview.isNotEmpty) ...[
                  Text(notasPreview, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: theme.secondaryText)),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: isEs ? 'Reimprimir / Ver Récipe' : 'Reprint / View Prescription',
            icon: Icon(Icons.print_outlined, color: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7), size: 18),
            onPressed: () => _reimprimirRecipeReal(c, pac, fechaStr),
          ),
          IconButton(
            tooltip: isEs ? 'Abrir expediente' : 'Open chart',
            icon: Icon(Icons.folder_open_rounded, color: theme.secondaryText, size: 18),
            onPressed: () => _abrirWorkspaceConsulta(c),
          ),
        ],
      ),
    );
  }
}
