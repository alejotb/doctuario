import 'package:flutter/material.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/doctor_subscription_service.dart';
import '../../services/i18n_service.dart';
import '../../services/special_treatment_service.dart';
import '../../services/venezuela_locations.dart';
import '../components/doctor_create_patient_dialog.dart';
import '../components/doctor_patient_import_dialog.dart';
import '../doctor_patient_detail/doctor_patient_detail_widget.dart';
import 'components/doctor_patient_card.dart';
import 'components/patient_filter_bar.dart';

/// Pantalla del directorio de pacientes para el médico.
///
/// Permite buscar por nombre/cédula/teléfono/email, filtrar por categorías
/// (Todos, Preferenciales, Foráneos) y por fecha de última cita, además de
/// ordenar alfabéticamente (A-Z / Z-A), por número de cédula o por última cita.
class DoctorPacientesListWidget extends StatefulWidget {
  final String idDoctor;

  const DoctorPacientesListWidget({
    super.key,
    required this.idDoctor,
  });

  static String routeName = 'DoctorPacientesList';
  static String routePath = '/doctorPacientesList';

  @override
  State<DoctorPacientesListWidget> createState() =>
      _DoctorPacientesListWidgetState();
}

class _DoctorPacientesListWidgetState extends State<DoctorPacientesListWidget> {
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  List<UsuariosRow> _pacientes = [];
  final Map<String, int> _conteoCitasPorPaciente = {};
  final Map<String, DateTime?> _ultimaCitaPorPaciente = {};
  final Map<String, bool> _esPreferencialMap = {};

  // Filtros y ordenamiento activos
  String _filtroActivo = 'todos';
  String _ordenSeleccionado = 'alfabetico_asc';
  DateTimeRange? _filtroRangoFechas;

  @override
  void initState() {
    super.initState();
    _cargarPacientes();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Carga únicamente los pacientes que han tenido al menos una consulta real con este doctor
  Future<void> _cargarPacientes() async {
    setState(() => _isLoading = true);
    _conteoCitasPorPaciente.clear();
    _ultimaCitaPorPaciente.clear();
    _esPreferencialMap.clear();

    try {
      final docClient = DualDatabaseConfig.instance.doctorClient;

      // 1. Obtener citas del doctor (solo consultas reales: completadas/atendidas o en_consulta)
      final citas = await CitasTable().queryRows(
        queryFn: (q) => q.eq('id_doctor', widget.idDoctor),
      );

      // 2. Obtener historias clínicas registradas por este doctor
      final historias = await HistoriasClinicasTable().queryRows(
        queryFn: (q) => q.eq('id_doctor', widget.idDoctor),
      );

      final Set<String> pacienteIds = {};
      final Map<String, Set<String>> citasUnicasContadas = {};

      for (final c in citas) {
        final pid = c.idPaciente ?? '';
        if (pid.isEmpty || pid == widget.idDoctor) continue;
        final st = (c.estado ?? '').toLowerCase().trim();
        final esConsultaReal = st == 'completada' ||
            st == 'atendida' ||
            st == 'en_consulta' ||
            c.esBorrador == true;
        if (!esConsultaReal) continue;

        pacienteIds.add(pid);
        citasUnicasContadas.putIfAbsent(pid, () => <String>{}).add(c.id);

        final f = c.fechaHora?.toLocal();
        if (f != null) {
          final prev = _ultimaCitaPorPaciente[pid];
          if (prev == null || f.isAfter(prev)) {
            _ultimaCitaPorPaciente[pid] = f;
          }
        }
      }

      for (final h in historias) {
        final pid = h.idPaciente ?? '';
        if (pid.isEmpty || pid == widget.idDoctor) continue;
        // Ignorar fichas vacías sin contenido clínico ni cita real
        final tieneContenido = (h.diagnostico?.trim().isNotEmpty ?? false) ||
            (h.tratamiento?.trim().isNotEmpty ?? false) ||
            (h.motivoConsulta?.trim().isNotEmpty ?? false) ||
            (h.idCita != null && h.idCita!.isNotEmpty);
        if (!tieneContenido) continue;

        pacienteIds.add(pid);
        final key = (h.idCita != null && h.idCita!.isNotEmpty) ? h.idCita! : 'hist_${h.id}';
        citasUnicasContadas.putIfAbsent(pid, () => <String>{}).add(key);

        final f = h.fechaEfectiva;
        final prev = _ultimaCitaPorPaciente[pid];
        if (prev == null || f.isAfter(prev)) {
          _ultimaCitaPorPaciente[pid] = f;
        }
      }

      for (final entry in citasUnicasContadas.entries) {
        _conteoCitasPorPaciente[entry.key] = entry.value.length;
      }

      // Excluir estrictamente cualquier paciente con 0 consultas reales conmigo
      pacienteIds.removeWhere((pid) => (_conteoCitasPorPaciente[pid] ?? 0) <= 0);

      // 3. Consultar únicamente los datos de esos pacientes reales
      final Map<String, Map<String, dynamic>> pacienteMap = {};
      if (pacienteIds.isNotEmpty) {
        final idsList = pacienteIds.toList();
        try {
          final resPac = await docClient
              .from('pacientes')
              .select()
              .inFilter('id', idsList);
          for (final item in (resPac as List)) {
            final m = Map<String, dynamic>.from(item);
            final pid = m['id']?.toString() ?? '';
            if (pid.isNotEmpty && pid != widget.idDoctor) {
              pacienteMap[pid] = m;
            }
          }
        } catch (e) {
          debugPrint('Error leyendo pacientes filtrados: $e');
        }

        try {
          final usrs = await UsuariosTable().queryRows(
            queryFn: (q) => q.inFilter('id', idsList),
          );
          for (final u in usrs) {
            if (u.id == widget.idDoctor) continue;
            if (pacienteMap.containsKey(u.id)) {
              final existing = pacienteMap[u.id]!;
              if ((existing['nombre']?.toString().trim().isEmpty ?? true) &&
                  (u.nombre?.trim().isNotEmpty ?? false)) {
                existing['nombre'] = u.nombre;
              }
              if ((existing['cedula']?.toString().trim().isEmpty ?? true) &&
                  (u.cedula?.trim().isNotEmpty ?? false)) {
                existing['cedula'] = u.cedula;
              }
              if ((existing['telefono']?.toString().trim().isEmpty ?? true) &&
                  (u.telefono?.trim().isNotEmpty ?? false)) {
                existing['telefono'] = u.telefono;
              }
              if ((existing['ciudad_origen']?.toString().trim().isEmpty ?? true) &&
                  (u.ciudadOrigen?.trim().isNotEmpty ?? false)) {
                existing['ciudad_origen'] = u.ciudadOrigen;
              }
              if ((existing['foto_url']?.toString().trim().isEmpty ?? true) &&
                  (u.fotoUrl?.trim().isNotEmpty ?? false)) {
                existing['foto_url'] = u.fotoUrl;
              }
              if (u.rol != null && u.rol!.trim().isNotEmpty) {
                existing['rol'] = u.rol;
              }
              if (u.genero != null && u.genero!.trim().isNotEmpty) {
                existing['genero'] = u.genero;
              }
            } else {
              pacienteMap[u.id] = Map<String, dynamic>.from(u.data);
            }
          }
        } catch (_) {}
      }

      final List<UsuariosRow> usuarios =
          pacienteMap.values.map((d) => UsuariosRow(d)).toList();
      usuarios.removeWhere((u) => u.id == widget.idDoctor);

      // 4. Determinar pacientes preferenciales en paralelo
      final prefEntries = await Future.wait(
        usuarios.map((u) async {
          final esPref = await SpecialTreatmentService()
              .esPacientePreferencialDelDoctor(
            idDoctor: widget.idDoctor,
            idPaciente: u.id,
          );
          return MapEntry(u.id, esPref);
        }),
      );
      _esPreferencialMap.addEntries(prefEntries);

      _pacientes = usuarios;
    } catch (e) {
      debugPrint('Error al cargar pacientes del doctor: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Retorna la lista de pacientes filtrada por búsqueda, estado, fechas y orden
  List<UsuariosRow> get _pacientesFiltrados {
    final query = VenezuelaLocations.normalize(_searchController.text);
    final filtrados = _pacientes.where((p) {
      if (_filtroActivo == 'preferenciales' &&
          _esPreferencialMap[p.id] != true) {
        return false;
      }
      if (_filtroActivo == 'foraneos' && p.esForaneo != true) {
        return false;
      }

      // Filtro por fecha de última cita
      if (_filtroRangoFechas != null) {
        final f = _ultimaCitaPorPaciente[p.id];
        if (f == null) return false;
        final start = DateTime(
          _filtroRangoFechas!.start.year,
          _filtroRangoFechas!.start.month,
          _filtroRangoFechas!.start.day,
        );
        final end = DateTime(
          _filtroRangoFechas!.end.year,
          _filtroRangoFechas!.end.month,
          _filtroRangoFechas!.end.day,
          23,
          59,
          59,
        );
        if (f.isBefore(start) || f.isAfter(end)) {
          return false;
        }
      }

      if (query.isEmpty) return true;
      final nom = VenezuelaLocations.normalize(p.nombre ?? '');
      final ced = VenezuelaLocations.normalize(p.cedula ?? '');
      final tlf = VenezuelaLocations.normalize(p.telefono ?? '');
      final eml = VenezuelaLocations.normalize(p.email ?? '');
      return nom.contains(query) ||
          ced.contains(query) ||
          tlf.contains(query) ||
          eml.contains(query);
    }).toList();

    // Ordenamiento dinámico
    switch (_ordenSeleccionado) {
      case 'alfabetico_asc':
        filtrados.sort((a, b) =>
            (a.nombre ?? '').toLowerCase().compareTo((b.nombre ?? '').toLowerCase()));
        break;
      case 'alfabetico_desc':
        filtrados.sort((a, b) =>
            (b.nombre ?? '').toLowerCase().compareTo((a.nombre ?? '').toLowerCase()));
        break;
      case 'cedula':
        filtrados.sort((a, b) {
          final cA = (a.cedula ?? '').replaceAll(RegExp(r'[^0-9]'), '');
          final cB = (b.cedula ?? '').replaceAll(RegExp(r'[^0-9]'), '');
          final numA = int.tryParse(cA);
          final numB = int.tryParse(cB);
          if (numA != null && numB != null) {
            return numA.compareTo(numB);
          }
          return (a.cedula ?? '').compareTo(b.cedula ?? '');
        });
        break;
      case 'ultima_cita':
        filtrados.sort((a, b) {
          final fA = _ultimaCitaPorPaciente[a.id];
          final fB = _ultimaCitaPorPaciente[b.id];
          if (fA == null && fB == null) return 0;
          if (fA == null) return 1;
          if (fB == null) return -1;
          return fB.compareTo(fA);
        });
        break;
    }

    return filtrados;
  }

  /// Despliega un selector compacto de fecha / rango para filtrar por última cita
  Future<void> _seleccionarRangoFechas() async {
    final DateTime now = DateTime.now();
    final hoy = DateTime(now.year, now.month, now.day);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.date_range_rounded, color: Color(0xFF0284C7), size: 20),
            SizedBox(width: 8),
            Text('Filtrar por fecha de cita', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  label: const Text('Hoy'),
                  onPressed: () {
                    setState(() => _filtroRangoFechas = DateTimeRange(start: hoy, end: hoy));
                    Navigator.pop(ctx);
                  },
                ),
                ActionChip(
                  label: const Text('Últimos 7 días'),
                  onPressed: () {
                    setState(() => _filtroRangoFechas = DateTimeRange(start: hoy.subtract(const Duration(days: 7)), end: hoy));
                    Navigator.pop(ctx);
                  },
                ),
                ActionChip(
                  label: const Text('Últimos 30 días'),
                  onPressed: () {
                    setState(() => _filtroRangoFechas = DateTimeRange(start: hoy.subtract(const Duration(days: 30)), end: hoy));
                    Navigator.pop(ctx);
                  },
                ),
                ActionChip(
                  label: const Text('Este mes'),
                  onPressed: () {
                    setState(() => _filtroRangoFechas = DateTimeRange(start: DateTime(now.year, now.month, 1), end: hoy));
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today_rounded, size: 16),
              label: const Text('Elegir un día específico'),
              onPressed: () async {
                Navigator.pop(ctx);
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _filtroRangoFechas?.start ?? hoy,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(now.year + 1),
                );
                if (picked != null && mounted) {
                  setState(() => _filtroRangoFechas = DateTimeRange(start: picked, end: picked));
                }
              },
            ),
          ],
        ),
        actions: [
          if (_filtroRangoFechas != null)
            TextButton(
              onPressed: () {
                _limpiarFiltroFechas();
                Navigator.pop(ctx);
              },
              child: const Text('Limpiar'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _limpiarFiltroFechas() {
    setState(() => _filtroRangoFechas = null);
  }

  @override
  Widget build(BuildContext context) {
    final lista = _pacientesFiltrados;
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    final totalPreferenciales =
        _esPreferencialMap.values.where((v) => v == true).length;
    final totalForaneos = _pacientes.where((p) => p.esForaneo == true).length;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargarPacientes,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isDesktop ? 24 : 16,
                        isDesktop ? 24 : 16,
                        isDesktop ? 24 : 16,
                        12,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1200),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const DoctorReadOnlyBannerWidget(),
                              // Stitch Page Header + CTA
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isEs ? 'Mis pacientes' : 'My patients',
                                        style: isDesktop
                                            ? theme.displayLg
                                            : theme.displayLgMobile,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isEs
                                            ? 'Directorio clínico y expedientes de tus pacientes'
                                            : 'Clinical directory and patient records',
                                        style: theme.bodyMd.copyWith(
                                            color: theme.secondaryText),
                                      ),
                                    ],
                                  ),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      OutlinedButton.icon(
                                        icon: const Icon(
                                            Icons.drive_folder_upload_outlined,
                                            size: 17),
                                        label: Text(
                                          isEs ? 'Importar' : 'Import',
                                          style: theme.labelMd
                                              .copyWith(color: theme.primary),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: theme.primary,
                                          side: BorderSide(
                                              color: theme.borderColor),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 10),
                                        ),
                                        onPressed: () async {
                                          if (DoctorSubscriptionService
                                              .instance.isReadOnly) {
                                            DoctorSubscriptionService.instance
                                                .mostrarModalRestriccionPago(
                                                    context);
                                            return;
                                          }
                                          final res =
                                              await DoctorPatientImportDialog
                                                  .show(
                                            context,
                                            idDoctor: widget.idDoctor,
                                          );
                                          if (res == true) _cargarPacientes();
                                        },
                                      ),
                                      ElevatedButton.icon(
                                        icon: const Icon(
                                            Icons.person_add_alt_1_rounded,
                                            size: 17),
                                        label: Text(
                                          isEs
                                              ? 'Registrar paciente'
                                              : 'New patient',
                                          style: theme.labelMd.copyWith(
                                              color: theme.onPrimary),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: theme.primary,
                                          foregroundColor: theme.onPrimary,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 10),
                                        ),
                                        onPressed: () async {
                                          final creado =
                                              await DoctorCreatePatientDialog
                                                  .show(
                                            context,
                                            idDoctor: widget.idDoctor,
                                          );
                                          if (creado == true) {
                                            _cargarPacientes();
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              // 3 KPIs reales
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildKpiCard(
                                      theme,
                                      isEs
                                          ? 'Total pacientes'
                                          : 'Total patients',
                                      '${_pacientes.length}',
                                      Icons.groups_outlined,
                                      theme.primaryContainer,
                                      theme.onPrimaryContainer,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _buildKpiCard(
                                      theme,
                                      isEs ? 'Preferenciales' : 'Priority',
                                      '$totalPreferenciales',
                                      Icons.star_outline_rounded,
                                      theme.warningContainer,
                                      theme.onWarningContainer,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _buildKpiCard(
                                      theme,
                                      isEs ? 'Foráneos' : 'Out-of-town',
                                      '$totalForaneos',
                                      Icons.directions_car_outlined,
                                      theme.secondaryContainer,
                                      theme.onSecondaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              // Caja de búsqueda + filtros
                              Container(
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
                                      controller: _searchController,
                                      style: theme.bodyMd,
                                      onChanged: (_) => setState(() {}),
                                      decoration: InputDecoration(
                                        hintText: isEs
                                            ? 'Buscar por nombre, cédula, teléfono o correo...'
                                            : 'Search by name, ID, phone or email...',
                                        hintStyle: theme.bodySm,
                                        prefixIcon: Icon(Icons.search_rounded,
                                            size: 20,
                                            color: theme.secondaryText),
                                        suffixIcon:
                                            _searchController.text.isNotEmpty
                                                ? IconButton(
                                                    icon: const Icon(
                                                        Icons.close_rounded,
                                                        size: 18),
                                                    onPressed: () {
                                                      _searchController.clear();
                                                      setState(() {});
                                                    },
                                                  )
                                                : null,
                                        filled: true,
                                        fillColor: theme.primaryBackground,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                vertical: 10, horizontal: 14),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          borderSide: BorderSide(
                                              color: theme.borderColor),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          borderSide: BorderSide(
                                              color: theme.borderColor),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    PatientFilterBar(
                                      filtroActivo: _filtroActivo,
                                      onFiltroActivoChanged: (val) =>
                                          setState(() => _filtroActivo = val),
                                      ordenSeleccionado: _ordenSeleccionado,
                                      onOrdenChanged: (val) => setState(
                                          () => _ordenSeleccionado = val),
                                      filtroRangoFechas: _filtroRangoFechas,
                                      onSelectRangoFechas:
                                          _seleccionarRangoFechas,
                                      onClearRangoFechas: _limpiarFiltroFechas,
                                      totalPacientes: _pacientes.length,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (lista.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(theme, isEs),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        isDesktop ? 24 : 16,
                        4,
                        isDesktop ? 24 : 16,
                        32,
                      ),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final p = lista[index];
                            final esPref = _esPreferencialMap[p.id] == true;
                            final totalConsultas =
                                _conteoCitasPorPaciente[p.id] ?? 0;
                            final ultimaCita = _ultimaCitaPorPaciente[p.id];
                            return Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 1200),
                                child: DoctorPatientCard(
                                  paciente: p,
                                  esPreferencial: esPref,
                                  totalConsultas: totalConsultas,
                                  ultimaCita: ultimaCita,
                                  onTap: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            DoctorPatientDetailWidget(
                                          idDoctor: widget.idDoctor,
                                          idPaciente: p.id,
                                        ),
                                      ),
                                    );
                                    _cargarPacientes();
                                  },
                                ),
                              ),
                            );
                          },
                          childCount: lista.length,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildKpiCard(
    FlutterFlowTheme theme,
    String title,
    String value,
    IconData icon,
    Color iconBg,
    Color iconFg,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconFg, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: theme.labelSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(value, style: theme.metricLg),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(FlutterFlowTheme theme, bool isEs) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: theme.surfaceVariant,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _pacientes.isEmpty
                    ? Icons.person_search_outlined
                    : Icons.search_off_rounded,
                size: 48,
                color: theme.secondaryText,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _pacientes.isEmpty
                  ? (isEs
                      ? 'Aún no tienes pacientes registrados'
                      : 'No patients registered yet')
                  : (isEs
                      ? 'No se encontraron pacientes con esos criterios'
                      : 'No matching patients found'),
              textAlign: TextAlign.center,
              style: theme.titleMd,
            ),
            const SizedBox(height: 6),
            Text(
              _pacientes.isEmpty
                  ? (isEs
                      ? 'Puedes importar tus listas desde Excel/Word o registrar un nuevo paciente.'
                      : 'Import your lists from Excel/Word or register a new patient.')
                  : (isEs
                      ? 'Prueba cambiando el término de búsqueda o limpiando los filtros.'
                      : 'Try changing the search term or clearing filters.'),
              textAlign: TextAlign.center,
              style: theme.bodySm,
            ),
          ],
        ),
      ),
    );
  }
}
