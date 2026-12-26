import 'package:flutter/material.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/i18n_service.dart';
import '../../services/secretary_management_service.dart';

class DoctorSecretariesWidget extends StatefulWidget {
  final String idDoctor;
  const DoctorSecretariesWidget({super.key, required this.idDoctor});

  static String routeName = 'DoctorSecretaries';
  static String routePath = '/doctorSecretaries';

  @override
  State<DoctorSecretariesWidget> createState() =>
      _DoctorSecretariesWidgetState();
}

class _DoctorSecretariesWidgetState extends State<DoctorSecretariesWidget> {
  final _searchController = TextEditingController();
  List<DoctorSedesRow> _sedes = [];
  List<SecretaryAssignment> _secretarias = [];
  List<SecretaryAssignment> _pendientes = [];
  List<SecretaryCandidate> _candidatos = [];
  SecretaryCandidate? _selectedCandidate;
  String? _selectedSedeId;
  final Map<String, String> _pendingSedeSelection = {};
  bool _isLoading = true, _isSearching = false, _isSaving = false;

  @override
  void initState() {
    super.initState();
    I18nService.instance.addListener(_onLocaleChanged);
    _cargarDatos();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    I18nService.instance.removeListener(_onLocaleChanged);
    _searchController.dispose();
    super.dispose();
  }

  String _getEffectiveDoctorId() {
    final cur = SupaFlow.client.auth.currentUser?.id ?? '';
    return widget.idDoctor.trim().isNotEmpty ? widget.idDoctor.trim() : cur;
  }

  Future<void> _cargarDatos() async {
    setState(() => _isLoading = true);
    final docId = _getEffectiveDoctorId();
    List<DoctorSedesRow> sedes = [];
    try {
      if (docId.isNotEmpty) {
        sedes = await DoctorSedesTable()
            .queryRows(queryFn: (q) => q.eq('id_doctor', docId));
      }
      if (sedes.isEmpty) {
        sedes = await DoctorSedesTable().queryRows(queryFn: (q) => q);
      }
    } catch (_) {}
    if (sedes.isEmpty) {
      try {
        final res = await DualDatabaseConfig.instance.doctorClient
            .from('doctor_sedes')
            .select();
        sedes = (res as List)
            .map((r) => DoctorSedesRow(Map<String, dynamic>.from(r)))
            .toList();
      } catch (_) {}
    }

    List<SecretaryAssignment> activas = [], pendientes = [];
    try {
      if (docId.isNotEmpty) {
        activas = await SecretaryManagementService()
            .obtenerSecretariasDelDoctor(docId);
        pendientes = await SecretaryManagementService()
            .obtenerSolicitudesPendientesDelDoctor(docId);
      }
    } catch (e) {
      debugPrint('Error cargando listas: $e');
    }

    if (mounted) {
      setState(() {
        _sedes = sedes;
        if (_sedes.isNotEmpty) {
          if (_selectedSedeId == null ||
              !_sedes.any((s) => s.id == _selectedSedeId)) {
            _selectedSedeId = _sedes.first.id;
          }
          for (final p in pendientes) {
            _pendingSedeSelection.putIfAbsent(p.linkId, () => _selectedSedeId!);
          }
        } else {
          _selectedSedeId = null;
        }
        _secretarias = activas;
        _pendientes = pendientes;
        _isLoading = false;
      });
    }
  }

  Future<void> _ejecutarBusqueda(String q) async {
    final clean = q.trim();
    if (clean.length < 2) {
      setState(() => _candidatos = []);
      return;
    }
    setState(() => _isSearching = true);
    final results = await SecretaryManagementService()
        .buscarSecretarias(idDoctor: _getEffectiveDoctorId(), query: clean);
    if (mounted) {
      setState(() {
        _candidatos = results;
        _isSearching = false;
      });
    }
  }

  Future<void> _vincularCandidata() async {
    final isEs = I18nService.instance.isSpanish;
    if (_selectedCandidate == null || _selectedSedeId == null) return;
    setState(() => _isSaving = true);
    try {
      await SecretaryManagementService().invitarOAsignarSecretaria(
        idDoctor: _getEffectiveDoctorId(),
        email: _selectedCandidate!.email,
        idSecretaria: _selectedCandidate!.id,
        idSede: _selectedSedeId!,
      );
      _selectedCandidate = null;
      _searchController.clear();
      _candidatos = [];
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: FlutterFlowTheme.of(context).primary,
          content: Text(isEs
              ? 'Secretaria asignada exitosamente.'
              : 'Secretary assigned successfully.'),
        ));
      }
      await _cargarDatos();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: FlutterFlowTheme.of(context).error,
          content: Text(e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')),
        ));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _aprobarSolicitud(SecretaryAssignment sec) async {
    final isEs = I18nService.instance.isSpanish;
    final sedeId = _pendingSedeSelection[sec.linkId] ?? _selectedSedeId;
    if (sedeId == null) return;
    setState(() => _isSaving = true);
    try {
      await SecretaryManagementService()
          .aprobarSolicitudSecretaria(linkId: sec.linkId, idSede: sedeId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: FlutterFlowTheme.of(context).success,
          content: Text(isEs
              ? 'Solicitud de ${sec.nombre} aprobada.'
              : 'Request from ${sec.nombre} approved.'),
        ));
      }
      await _cargarDatos();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: FlutterFlowTheme.of(context).error,
          content: Text('$e'),
        ));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _rechazarSolicitud(SecretaryAssignment sec) async {
    final isEs = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final conf = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(isEs ? 'Rechazar solicitud' : 'Reject request',
            style: theme.headlineMd),
        content: Text(
          isEs
              ? '¿Deseas rechazar a ${sec.nombre}?'
              : 'Reject link request from ${sec.nombre}?',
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
            child: Text(isEs ? 'Rechazar' : 'Reject'),
          ),
        ],
      ),
    );
    if (conf == true) {
      await SecretaryManagementService().rechazarSolicitudSecretaria(sec.linkId);
      await _cargarDatos();
    }
  }

  Future<void> _desvincular(SecretaryAssignment sec) async {
    final isEs = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final conf = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(isEs ? 'Desvincular secretaria' : 'Unlink secretary',
            style: theme.headlineMd),
        content: Text(
          isEs
              ? '¿Deseas desvincular a ${sec.nombre} (${sec.email})?'
              : 'Unlink ${sec.nombre} (${sec.email})?',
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
            child: Text(isEs ? 'Desvincular' : 'Unlink'),
          ),
        ],
      ),
    );
    if (conf == true) {
      await SecretaryManagementService().desvincularSecretaria(
          idDoctor: _getEffectiveDoctorId(), idSecretaria: sec.idSecretaria);
      await _cargarDatos();
    }
  }

  String _nombreDeSede(DoctorSedesRow s, bool isEs) {
    if (s.nombreSede != null && s.nombreSede!.trim().isNotEmpty) {
      return s.nombreSede!.trim();
    }
    if (s.numeroConsultorio != null && s.numeroConsultorio!.trim().isNotEmpty) {
      return s.numeroConsultorio!.trim();
    }
    if (s.ciudad != null && s.ciudad!.trim().isNotEmpty) {
      return isEs ? 'Consultorio en ${s.ciudad}' : 'Clinic in ${s.ciudad}';
    }
    return isEs ? 'Consultorio principal' : 'Main clinic';
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargarDatos,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(isDesktop ? 24 : 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEs ? 'Equipo de recepción' : 'Reception team',
                          style: isDesktop
                              ? theme.displayLg
                              : theme.displayLgMobile,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isEs
                              ? 'Administra las secretarias autorizadas para gestionar tu agenda y sedes'
                              : 'Manage secretaries authorized to coordinate your schedule and clinics',
                          style:
                              theme.bodyMd.copyWith(color: theme.secondaryText),
                        ),
                        const SizedBox(height: 20),
                        if (_pendientes.isNotEmpty) ...[
                          _buildPendingSection(theme, isEs),
                          const SizedBox(height: 20),
                        ],
                        _buildSearchAndAssignCard(theme, isEs),
                        const SizedBox(height: 24),
                        _buildSecretariesListSection(theme, isEs),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildPendingSection(FlutterFlowTheme theme, bool isEs) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.warningContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.warning.withValues(alpha: 0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.pending_actions_rounded,
                    color: theme.onWarningContainer, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isEs
                        ? 'Solicitudes pendientes de aprobación'
                        : 'Pending approval requests',
                    style: theme.titleMd
                        .copyWith(color: theme.onWarningContainer),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                    color: theme.warning,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_pendientes.length}',
                    style: theme.labelSm.copyWith(
                      color: Colors.white,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              isEs
                  ? 'Secretarias que solicitaron vincularse contigo. Selecciona su sede y apruébalas:'
                  : 'Secretaries requesting to link with you. Select clinic and approve:',
              style: theme.bodySm.copyWith(color: theme.onWarningContainer),
            ),
            const SizedBox(height: 12),
            ..._pendientes.map((sec) => _buildPendingCard(sec, theme, isEs)),
          ],
        ),
      );

  Widget _buildPendingCard(
      SecretaryAssignment sec, FlutterFlowTheme theme, bool isEs) {
    final curSede = _pendingSedeSelection[sec.linkId] ?? _selectedSedeId;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.warningContainer,
                backgroundImage:
                    (sec.fotoUrl != null && sec.fotoUrl!.isNotEmpty)
                        ? NetworkImage(sec.fotoUrl!)
                        : null,
                child: (sec.fotoUrl == null || sec.fotoUrl!.isEmpty)
                    ? Icon(Icons.person_outline_rounded,
                        color: theme.onWarningContainer, size: 20)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sec.nombre, style: theme.labelLg),
                    Text(sec.email, style: theme.bodySm),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_sedes.isNotEmpty)
            DropdownButtonFormField<String>(
              key: ValueKey('pend_sede_${sec.linkId}_$curSede'),
              initialValue: curSede,
              dropdownColor: theme.cardSurface,
              style: theme.bodyMd,
              decoration: InputDecoration(
                labelText: isEs ? 'Asignar a sede' : 'Assign to clinic',
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              items: _sedes
                  .map((s) => DropdownMenuItem(
                        value: s.id,
                        child: Text(_nombreDeSede(s, isEs), style: theme.bodyMd),
                      ))
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _pendingSedeSelection[sec.linkId] = val);
                }
              },
            ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: _isSaving ? null : () => _rechazarSolicitud(sec),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.onErrorContainer,
                  backgroundColor: theme.errorContainer,
                  side: BorderSide(color: theme.error.withValues(alpha: 0.35)),
                ),
                icon: const Icon(Icons.close_rounded, size: 15),
                label: Text(isEs ? 'Rechazar' : 'Reject'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _isSaving ? null : () => _aprobarSolicitud(sec),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.success,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                icon: const Icon(Icons.check_rounded, size: 15),
                label: Text(isEs ? 'Aceptar' : 'Accept'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndAssignCard(FlutterFlowTheme theme, bool isEs) =>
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
                Icon(Icons.person_search_outlined,
                    color: theme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isEs
                        ? 'Buscar y asignar secretaria'
                        : 'Search and assign secretary',
                    style: theme.titleMd,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              isEs
                  ? 'Busca a tu secretaria por nombre o correo para vincularla a una sede:'
                  : 'Search your secretary by name or email to link her to a clinic:',
              style: theme.bodySm,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _searchController,
              onChanged: _ejecutarBusqueda,
              style: theme.bodyMd,
              decoration: InputDecoration(
                labelText:
                    isEs ? 'Buscar por nombre o correo' : 'Search by name or email',
                hintText: isEs
                    ? 'Ej: María o secretaria@ejemplo.com'
                    : 'E.g: Mary or sec@example.com',
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                suffixIcon: _isSearching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2)))
                    : (_searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _candidatos = []);
                            })
                        : null),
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
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
            if (_candidatos.isNotEmpty && _selectedCandidate == null) ...[
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 190),
                decoration: BoxDecoration(
                  color: theme.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.borderColor),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _candidatos.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: theme.borderColor),
                  itemBuilder: (_, i) {
                    final c = _candidatos[i];
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: theme.primaryContainer,
                        backgroundImage:
                            (c.fotoUrl != null && c.fotoUrl!.isNotEmpty)
                                ? NetworkImage(c.fotoUrl!)
                                : null,
                        child: (c.fotoUrl == null || c.fotoUrl!.isEmpty)
                            ? Icon(Icons.person_outline_rounded,
                                color: theme.onPrimaryContainer, size: 17)
                            : null,
                      ),
                      title: Text(c.nombre, style: theme.labelMd),
                      subtitle: Text(c.email, style: theme.bodySm),
                      trailing: Icon(Icons.add_circle_outline_rounded,
                          color: theme.primary, size: 18),
                      onTap: () => setState(() {
                        _selectedCandidate = c;
                        _candidatos = [];
                      }),
                    );
                  },
                ),
              ),
            ],
            if (_selectedCandidate != null) ...[
              const SizedBox(height: 12),
              _buildSelectedCandidateCard(theme, isEs),
            ],
          ],
        ),
      );

  Widget _buildSelectedCandidateCard(FlutterFlowTheme theme, bool isEs) {
    final c = _selectedCandidate!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.primaryContainer
            .withValues(alpha: theme.isDark ? 0.35 : 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.primaryContainer,
                backgroundImage:
                    (c.fotoUrl != null && c.fotoUrl!.isNotEmpty)
                        ? NetworkImage(c.fotoUrl!)
                        : null,
                child: (c.fotoUrl == null || c.fotoUrl!.isEmpty)
                    ? Icon(Icons.person_outline_rounded,
                        color: theme.onPrimaryContainer, size: 20)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.nombre, style: theme.labelLg),
                    Text(c.email,
                        style: theme.bodySm.copyWith(color: theme.primary)),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.close_rounded,
                    size: 18, color: theme.secondaryText),
                tooltip: isEs ? 'Cambiar' : 'Change',
                onPressed: () => setState(() => _selectedCandidate = null),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_sedes.isNotEmpty)
            DropdownButtonFormField<String>(
              key: ValueKey('sel_cand_sede_$_selectedSedeId'),
              initialValue: _selectedSedeId,
              dropdownColor: theme.cardSurface,
              style: theme.bodyMd,
              decoration: InputDecoration(
                labelText: isEs ? 'Asignar a sede' : 'Assign to clinic',
                prefixIcon: const Icon(Icons.apartment_rounded, size: 18),
                filled: true,
                fillColor: theme.cardSurface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              items: _sedes
                  .map((s) => DropdownMenuItem(
                        value: s.id,
                        child: Text(_nombreDeSede(s, isEs),
                            overflow: TextOverflow.ellipsis,
                            style: theme.bodyMd),
                      ))
                  .toList(),
              onChanged: (val) => setState(() => _selectedSedeId = val),
            )
          else
            Text(
              isEs
                  ? 'Debes registrar al menos una sede.'
                  : 'Register a clinic first.',
              style: theme.bodySm.copyWith(color: theme.warning),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton.icon(
              onPressed:
                  (_isSaving || _sedes.isEmpty) ? null : _vincularCandidata,
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                foregroundColor: theme.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              icon: _isSaving
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: theme.onPrimary))
                  : const Icon(Icons.check_circle_outline_rounded, size: 17),
              label: Text(
                isEs
                    ? 'Vincular secretaria seleccionada'
                    : 'Link selected secretary',
                style: theme.labelLg.copyWith(color: theme.onPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecretariesListSection(FlutterFlowTheme theme, bool isEs) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isEs ? 'Secretarias vinculadas' : 'Assigned secretaries',
                style: theme.headlineMd,
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.surfaceVariant,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Text(
                  '${_secretarias.length}',
                  style: theme.labelSm.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_secretarias.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: theme.cardSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.borderColor),
              ),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.people_outline_rounded,
                        size: 40, color: theme.secondaryText),
                    const SizedBox(height: 10),
                    Text(
                      isEs
                          ? 'No tienes secretarias vinculadas'
                          : 'No secretaries assigned yet',
                      style: theme.titleMd,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isEs
                          ? 'Busca arriba a tu secretaria o revisa solicitudes pendientes.'
                          : 'Search above or review pending requests.',
                      style: theme.bodySm,
                    ),
                  ],
                ),
              ),
            )
          else
            ..._secretarias.map((sec) => _buildSecretaryCard(sec, theme, isEs)),
        ],
      );

  Widget _buildSecretaryCard(
      SecretaryAssignment sec, FlutterFlowTheme theme, bool isEs) {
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
          CircleAvatar(
            radius: 20,
            backgroundColor: theme.primaryContainer,
            backgroundImage: (sec.fotoUrl != null && sec.fotoUrl!.isNotEmpty)
                ? NetworkImage(sec.fotoUrl!)
                : null,
            child: (sec.fotoUrl == null || sec.fotoUrl!.isEmpty)
                ? Icon(Icons.person_outline_rounded,
                    color: theme.onPrimaryContainer, size: 22)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sec.nombre, style: theme.titleMd),
                Text(sec.email, style: theme.bodySm),
                if (sec.nombreSede != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.surfaceVariant,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.apartment_rounded,
                            size: 12, color: theme.primary),
                        const SizedBox(width: 4),
                        Text(sec.nombreSede!, style: theme.labelSm),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.delete_outline_rounded,
                color: theme.error, size: 20),
            tooltip: isEs ? 'Desvincular' : 'Unlink',
            onPressed: () => _desvincular(sec),
          ),
        ],
      ),
    );
  }
}
