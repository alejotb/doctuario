import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/doctor_consultation_draft_service.dart';
import '../../services/doctor_print_template_service.dart';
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
      onVolverConBorrador: _cargarConsultas,
    );
  }

  Future<void> _descartarBorrador(CitasRow cita) async {
    final isEs = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(isEs ? 'Descartar borrador' : 'Discard draft',
            style: theme.headlineMd),
        content: Text(
          isEs
              ? '¿Estás seguro de descartar este borrador? Los datos no guardados se perderán y la cita volverá a su estado programado.'
              : 'Are you sure you want to discard this draft? Unsaved data will be lost and the appointment will return to scheduled status.',
          style: theme.bodyMd,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isEs ? 'Cancelar' : 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: theme.error,
                foregroundColor: Colors.white,
                elevation: 0),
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
      return nombre.contains(query) ||
          cedula.contains(query) ||
          motivo.contains(query) ||
          notas.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isEs = context.isEs;
    final locale = context.dateLocale;
    final theme = FlutterFlowTheme.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    final borradoresFiltrados = _filtrarCitas(_citasBorradores);
    final realizadasFiltradas = _filtrarCitas(_citasRealizadas);
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: canPop
          ? AppBar(
              backgroundColor: theme.cardSurface,
              foregroundColor: theme.primaryText,
              elevation: 0,
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(height: 1, color: theme.borderColor),
              ),
              title: Text(
                isEs ? 'Consultas y borradores' : 'Consultations & drafts',
                style: theme.headlineMd,
              ),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargarConsultas,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(isDesktop ? 24 : 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!canPop) ...[
                          Text(
                            isEs
                                ? 'Consultas realizadas'
                                : 'Completed consultations',
                            style: isDesktop
                                ? theme.displayLg
                                : theme.displayLgMobile,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isEs
                                ? 'Retoma borradores activos o consulta y reimprime récipes de tus atenciones'
                                : 'Resume active drafts or review and reprint past consultation records',
                            style: theme.bodyMd
                                .copyWith(color: theme.secondaryText),
                          ),
                          const SizedBox(height: 16),
                        ],
                        _buildHeaderFiltros(isEs, theme),
                        const SizedBox(height: 20),
                        if (_filtroActivo != 'completadas' &&
                            borradoresFiltrados.isNotEmpty) ...[
                          _buildSeccionBorradores(
                              borradoresFiltrados, isEs, locale, theme),
                          const SizedBox(height: 24),
                        ],
                        if (_filtroActivo != 'borradores')
                          _buildSeccionRealizadas(
                              realizadasFiltradas, isEs, locale, theme),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildHeaderFiltros(bool isEs, FlutterFlowTheme theme) {
    final total = _citasBorradores.length + _citasRealizadas.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchCtrl,
            style: theme.bodyMd,
            decoration: InputDecoration(
              hintText: isEs
                  ? 'Buscar por paciente, cédula o diagnóstico...'
                  : 'Search by patient, ID or diagnosis...',
              hintStyle: theme.bodySm,
              prefixIcon: Icon(Icons.search_rounded,
                  size: 20, color: theme.secondaryText),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: theme.borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: theme.borderColor),
              ),
              filled: true,
              fillColor: theme.primaryBackground,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFiltroChip(
                    'todos', isEs ? 'Todas ($total)' : 'All ($total)', theme),
                const SizedBox(width: 8),
                _buildFiltroChip(
                    'borradores',
                    '${isEs ? "Borradores" : "Drafts"} (${_citasBorradores.length})',
                    theme),
                const SizedBox(width: 8),
                _buildFiltroChip(
                    'completadas',
                    '${isEs ? "Realizadas" : "Completed"} (${_citasRealizadas.length})',
                    theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFiltroChip(String key, String label, FlutterFlowTheme theme) {
    final isSel = _filtroActivo == key;
    return InkWell(
      onTap: () => setState(() => _filtroActivo = key),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSel ? theme.primary : theme.cardSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: isSel ? theme.primary : theme.borderColor),
        ),
        child: Text(
          label,
          style: theme.labelMd.copyWith(
            color: isSel ? theme.onPrimary : theme.primaryText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _buildSeccionBorradores(
      List<CitasRow> lista, bool isEs, String locale, FlutterFlowTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.edit_note_rounded,
                color: theme.warning, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isEs
                    ? 'Consultas en borrador / en curso (${lista.length})'
                    : 'Draft / in-progress consultations (${lista.length})',
                style: theme.headlineMd,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Column(
          children: lista
              .map((c) => _buildCardBorrador(c, isEs, locale, theme))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildCardBorrador(
      CitasRow c, bool isEs, String locale, FlutterFlowTheme theme) {
    final pac = _pacientesMap[c.idPaciente];
    final nombre = pac?.nombre ?? (isEs ? 'Paciente' : 'Patient');
    final fechaStr = c.fechaHora != null
        ? DateFormat('dd/MM/yyyy · hh:mm a', locale)
            .format(c.fechaHora!.toLocal())
        : (isEs ? 'Fecha' : 'Date');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.warningContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.warning.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: theme.cardSurface.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.pending_actions_rounded,
                color: theme.onWarningContainer, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(nombre, style: theme.titleMd),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: theme.cardSurface.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isEs ? 'Borrador activo' : 'Active draft',
                        style: theme.labelSm.copyWith(
                          fontSize: 10,
                          color: theme.onWarningContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '$fechaStr · ${c.motivo ?? (isEs ? "Consulta" : "Consultation")}',
                  style: theme.bodySm.copyWith(
                    color: theme.onWarningContainer.withValues(alpha: 0.85),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.primary,
              foregroundColor: theme.onPrimary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            icon: const Icon(Icons.play_arrow_rounded, size: 16),
            label: Text(
              isEs ? 'Continuar' : 'Resume',
              style: theme.labelMd.copyWith(color: theme.onPrimary),
            ),
            onPressed: () => _abrirWorkspaceConsulta(c),
          ),
          IconButton(
            tooltip: isEs ? 'Descartar borrador' : 'Discard draft',
            icon: Icon(Icons.delete_outline_rounded,
                color: theme.error, size: 20),
            onPressed: () => _descartarBorrador(c),
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionRealizadas(
      List<CitasRow> lista, bool isEs, String locale, FlutterFlowTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.check_circle_outline_rounded,
                color: theme.success, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isEs
                    ? 'Historial de consultas realizadas (${lista.length})'
                    : 'Completed consultations (${lista.length})',
                style: theme.headlineMd,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (lista.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.cardSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.borderColor),
            ),
            child: Center(
              child: Text(
                isEs
                    ? 'No se encontraron consultas realizadas.'
                    : 'No completed consultations found.',
                style: theme.bodySm,
              ),
            ),
          )
        else
          Column(
            children: lista
                .map((c) => _buildCardRealizada(c, isEs, locale, theme))
                .toList(),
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
      // Buscar ESTRICTAMENTE la historia de ESTA cita (nunca mezclar datos de otra consulta)
      final res = await docClient
          .from('historias_clinicas')
          .select()
          .eq('id_cita', c.id)
          .order('created_at', ascending: false)
          .limit(1);
      if (res.isNotEmpty) {
        historiaMap = Map<String, dynamic>.from(res.first);
      }
    } catch (e) {
      debugPrint('Nota consultando historia clínica para reimpresión: $e');
    }

    if (!mounted) return;

    final isEs = context.isEs;
    final nombre = pac?.nombre ?? (isEs ? 'Paciente' : 'Patient');
    final datosExtra = (historiaMap?['datos_historia_json'] is Map)
        ? Map<String, dynamic>.from(historiaMap!['datos_historia_json'] as Map)
        : <String, dynamic>{};

    final tipoDoc = datosExtra['tipo_documento']?.toString() ?? DoctorDocumentTypes.receta;
    final tituloDoc = DoctorDocumentTypes.title(tipoDoc, isEs: isEs);

    final diagHistoria = historiaMap?['diagnostico']?.toString().trim();
    final tratHistoria = historiaMap?['tratamiento']?.toString().trim();
    final medsHistoria = datosExtra['medicamentos']?.toString().trim();
    final tiempoTrat = datosExtra['tiempo_tratamiento']?.toString().trim();
    final diasReposo = tipoDoc == DoctorDocumentTypes.reposo
        ? datosExtra['dias_reposo']?.toString().trim()
        : null;
    final reposoUnidad = datosExtra['reposo_unidad']?.toString().trim();
    final validoHastaRaw = datosExtra['valido_hasta']?.toString().trim();
    final fechaValidez = (validoHastaRaw != null && validoHastaRaw.isNotEmpty)
        ? DateTime.tryParse(validoHastaRaw)?.toLocal()
        : null;
    final notasLimpias = (c.notasMedicas != null &&
            !c.notasMedicas!.trim().startsWith('{'))
        ? c.notasMedicas!.trim()
        : null;

    final diagnosticoFinal = (diagHistoria != null && diagHistoria.isNotEmpty)
        ? diagHistoria
        : (notasLimpias ?? c.motivo ?? '');

    final contenidoFinal = (medsHistoria != null && medsHistoria.isNotEmpty)
        ? medsHistoria
        : ((tratHistoria != null && tratHistoria.isNotEmpty) ? tratHistoria : '');

    final fechaConsulta = historiaMap?['fecha_finalizacion'] != null
        ? (DateTime.tryParse(historiaMap!['fecha_finalizacion'].toString())?.toLocal() ?? c.fechaHora)
        : (historiaMap?['fecha_consulta'] != null
            ? (DateTime.tryParse(historiaMap!['fecha_consulta'].toString())?.toLocal() ?? c.fechaHora)
            : c.fechaHora);

    await MedicalPrintPreviewDialog.show(
      context,
      tituloDocumento: tituloDoc,
      tipoDocumento: tipoDoc,
      idDoctor: widget.idDoctor,
      idCita: c.id,
      doctorNombre: 'Doctor',
      pacienteNombre: nombre,
      pacienteIdentificacion: pac?.cedula,
      diagnostico: diagnosticoFinal,
      contenidoPrincipal: contenidoFinal,
      medicamentos: (medsHistoria != null && medsHistoria.isNotEmpty) ? medsHistoria : null,
      tiempoTratamiento: (tiempoTrat != null && tiempoTrat.isNotEmpty) ? tiempoTrat : null,
      diasReposo: (diasReposo != null && diasReposo.isNotEmpty) ? diasReposo : null,
      reposoUnidad: reposoUnidad,
      motivoConsulta: historiaMap?['motivo_consulta']?.toString() ?? c.motivo,
      examenFisico: historiaMap?['examen_fisico']?.toString(),
      fecha: fechaConsulta ?? DateTime.now(),
      fechaValidez: fechaValidez,
    );
  }

  Widget _buildCardRealizada(
      CitasRow c, bool isEs, String locale, FlutterFlowTheme theme) {
    final pac = _pacientesMap[c.idPaciente];
    final nombre = pac?.nombre ?? (isEs ? 'Paciente' : 'Patient');
    final fechaStr = c.fechaHora != null
        ? DateFormat('dd/MM/yyyy · hh:mm a', locale)
            .format(c.fechaHora!.toLocal())
        : (isEs ? 'Fecha' : 'Date');
    final notasPreview = (c.notasMedicas != null &&
            !c.notasMedicas!.trim().startsWith('{'))
        ? c.notasMedicas!.trim()
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: theme.successContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.check_rounded,
                color: theme.onSuccessContainer, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, style: theme.titleMd),
                Text(
                  isEs ? 'Atendido: $fechaStr' : 'Completed: $fechaStr',
                  style: theme.bodySm.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (notasPreview != null && notasPreview.isNotEmpty)
                  Text(
                    notasPreview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.bodySm,
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip:
                isEs ? 'Reimprimir / Ver récipe' : 'Reprint / View prescription',
            icon: Icon(Icons.print_outlined, color: theme.primary, size: 20),
            onPressed: () => _reimprimirRecipeReal(c, pac, fechaStr),
          ),
          IconButton(
            tooltip: isEs ? 'Abrir consulta' : 'Open visit',
            icon: Icon(Icons.folder_open_outlined,
                color: theme.secondaryText, size: 20),
            onPressed: () => _abrirWorkspaceConsulta(c),
          ),
        ],
      ),
    );
  }
}
