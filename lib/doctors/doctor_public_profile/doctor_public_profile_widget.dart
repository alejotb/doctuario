import 'package:flutter/material.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../flutter_flow/flutter_flow_util.dart';
import '../../appointments/request_appointment/request_appointment_widget.dart';
import '../../components/skeleton_shimmer.dart';
import '../../main.dart';
import '../../my_account/home/home_widget.dart';
import '../../services/doctors_service.dart';
import '../../services/i18n_service.dart';
import '../../services/specialties_service.dart';
import '../doctor_share_helper.dart';
import 'components/doctor_availability_slots_widget.dart';

class DoctorPublicProfileWidget extends StatefulWidget {
  final String idDoctor;
  final String? alias;
  final String? nombreDoctor;
  final String? especialidadDoctor;
  final String? fotoUrlDoctor;

  const DoctorPublicProfileWidget({
    super.key,
    this.idDoctor = '',
    this.alias,
    this.nombreDoctor,
    this.especialidadDoctor,
    this.fotoUrlDoctor,
  });

  static String routeName = 'DoctorPublicProfile';
  static String routePath = '/doctorPublicProfile';

  @override
  State<DoctorPublicProfileWidget> createState() => _DoctorPublicProfileWidgetState();
}

class _DoctorPublicProfileWidgetState extends State<DoctorPublicProfileWidget> {
  bool _isLoading = true;
  late String _resolvedDoctorId;
  UsuariosRow? _doctorUsuario;
  DoctoresRow? _doctorInfo;
  List<DoctorSedesRow> _sedes = [];
  List<HorariosDisponibilidadRow> _horarios = [];

  @override
  void initState() {
    super.initState();
    _resolvedDoctorId = widget.idDoctor;
    _cargarDatosDoctor();
  }

  Future<void> _cargarDatosDoctor() async {
    setState(() => _isLoading = true);
    try {
      _resolvedDoctorId = await DoctorsService.instance.resolveDoctorId(
        idDoctor: widget.idDoctor,
        alias: widget.alias,
      );

      if (_resolvedDoctorId.isEmpty) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final userRows = await UsuariosTable().queryRows(
        queryFn: (q) => q.eq('id', _resolvedDoctorId).limit(1),
      );
      if (userRows.isNotEmpty) _doctorUsuario = userRows.first;

      if (_doctorInfo == null) {
        final docRows = await DoctoresTable().queryRows(
          queryFn: (q) => q.eq('id', _resolvedDoctorId).limit(1),
        );
        if (docRows.isNotEmpty) _doctorInfo = docRows.first;
      }

      _sedes = await DoctorSedesTable().queryRows(
        queryFn: (q) => q.eq('id_doctor', _resolvedDoctorId),
      );

      _horarios = await HorariosDisponibilidadTable().queryRows(
        queryFn: (q) => q.eq('id_doctor', _resolvedDoctorId).eq('activo', true),
      );
    } catch (e) {
      debugPrint('Error cargando perfil público: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _irAAgendarCita({DateTime? fechaHora, String? idSede, String? modalidad}) {
    if (_resolvedDoctorId.isEmpty) return;
    final isEs = context.isEs;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RequestAppointmentWidget(
          idDoctor: _resolvedDoctorId,
          nombreDoctor: _doctorUsuario?.nombre ?? widget.nombreDoctor ?? 'Doctor',
          especialidadDoctor: _doctorInfo?.especialidad ?? widget.especialidadDoctor ?? (isEs ? 'Especialista' : 'Specialist'),
          fechaHoraInicial: fechaHora,
          idSedeInicial: idSede,
          modalidadInicial: modalidad,
        ),
      ),
    );
  }

  void _abrirModalCompartir() async {
    if (_doctorUsuario == null) return;
    final isEs = I18nService.instance.isSpanish;
    final texto = await DoctorShareHelper.generarTextoCompartirDoctor(
      doctorUsuario: _doctorUsuario!,
      doctorInfo: _doctorInfo ?? DoctoresRow({'especialidad': widget.especialidadDoctor}),
      sedes: _sedes,
      horarios: _horarios,
    );
    if (!mounted) return;
    final theme = FlutterFlowTheme.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(top: BorderSide(color: theme.borderColor)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEs ? 'Compartir Perfil Médico' : 'Share Doctor Profile',
                  style: theme.headlineMd,
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: theme.secondaryText),
                  onPressed: () => Navigator.pop(modalCtx),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isEs
                  ? 'Comparte la disponibilidad del Dr(a). ${_doctorUsuario?.nombre ?? widget.nombreDoctor ?? "Doctor"} para que otros pacientes agenden su cita.'
                  : 'Share Dr. ${_doctorUsuario?.nombre ?? widget.nombreDoctor ?? "Doctor"}\'s availability so other patients can book an appointment.',
              style: theme.bodySm,
            ),
            const SizedBox(height: 16),
            ListTile(
              tileColor: theme.successContainer,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              leading: CircleAvatar(
                backgroundColor: theme.success,
                child: const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 18),
              ),
              title: Text(
                isEs ? 'Enviar por WhatsApp' : 'Send via WhatsApp',
                style: theme.labelLg.copyWith(color: theme.onSuccessContainer),
              ),
              subtitle: Text(
                isEs ? 'Comparte sedes y horarios por chat' : 'Share clinics and schedules via chat',
                style: theme.bodySm.copyWith(color: theme.onSuccessContainer.withValues(alpha: 0.85)),
              ),
              trailing: Icon(Icons.chevron_right_rounded, color: theme.onSuccessContainer),
              onTap: () async {
                Navigator.pop(modalCtx);
                await DoctorShareHelper.compartirPorWhatsApp(texto);
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              tileColor: theme.primaryContainer,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              leading: CircleAvatar(
                backgroundColor: theme.primary,
                child: Icon(Icons.copy_rounded, color: theme.onPrimary, size: 18),
              ),
              title: Text(
                isEs ? 'Copiar al Portapapeles' : 'Copy to Clipboard',
                style: theme.labelLg.copyWith(color: theme.onPrimaryContainer),
              ),
              subtitle: Text(
                isEs ? 'Copia los datos de atención para pegar donde desees' : 'Copy office details to paste anywhere',
                style: theme.bodySm.copyWith(color: theme.onPrimaryContainer.withValues(alpha: 0.85)),
              ),
              trailing: Icon(Icons.chevron_right_rounded, color: theme.onPrimaryContainer),
              onTap: () async {
                Navigator.pop(modalCtx);
                await DoctorShareHelper.copiarAlPortapapeles(texto);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(isEs ? 'Perfil copiado al portapapeles.' : 'Profile copied to clipboard.'),
                    backgroundColor: theme.primary,
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildDoctorHeaderCard(
    FlutterFlowTheme theme,
    bool isEs,
    String nombre,
    String especialidad,
    String? fotoUrl,
    double? costo,
    String? biografia,
  ) {
    final parsed = SpecialtiesService.parseEspecialidadesCompuestas(especialidad);
    final mainSpec = parsed.especialidades.isNotEmpty ? parsed.especialidades.join(' • ') : especialidad;
    final subSpecs = parsed.subespecialidades.values.expand((e) => e).toList();
    final isVerified = (_doctorInfo?.estaAprobado == true) ||
        (_doctorInfo?.estadoVerificacion?.toLowerCase() == 'aprobado');
    final colegiatura = (_doctorInfo?.nroColegiatura ?? '').trim();
    final cleanNombre = nombre.replaceFirst(RegExp(r'^(dr\.|dra\.|doctor|doctora)\s+', caseSensitive: false), '').trim();
    final displayNombre = cleanNombre.isNotEmpty
        ? (isEs ? 'Dr(a). $cleanNombre' : 'Dr. $cleanNombre')
        : nombre;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 96,
                  height: 112,
                  color: theme.surfaceVariant,
                  child: (fotoUrl != null && fotoUrl.isNotEmpty)
                      ? Image.network(
                          fotoUrl,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          errorBuilder: (_, __, ___) => Center(
                            child: Icon(Icons.person_outline_rounded, size: 44, color: theme.secondaryText),
                          ),
                        )
                      : Center(
                          child: Icon(Icons.person_outline_rounded, size: 44, color: theme.secondaryText),
                        ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Solo renderizamos insignias basadas en datos reales registrados por el médico
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (isVerified)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: theme.successContainer,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_rounded, size: 13, color: theme.onSuccessContainer),
                                const SizedBox(width: 4),
                                Text(
                                  isEs ? 'Verificado' : 'Verified',
                                  style: theme.labelSm.copyWith(fontSize: 11, color: theme.onSuccessContainer),
                                ),
                              ],
                            ),
                          ),
                        if (colegiatura.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: theme.surfaceVariant,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                            child: Text(
                              'CM $colegiatura',
                              style: theme.labelSm.copyWith(
                                fontSize: 11,
                                color: theme.secondaryText,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      displayNombre,
                      style: theme.headlineLg.copyWith(fontSize: 22),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      mainSpec,
                      style: theme.titleMd.copyWith(color: theme.primary, fontSize: 14.5),
                    ),
                    if (costo != null && costo > 0) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: theme.secondaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isEs
                              ? 'Consulta: \$${costo.toStringAsFixed(0)} USD'
                              : 'Consultation: \$${costo.toStringAsFixed(0)} USD',
                          style: theme.labelMd.copyWith(
                            color: theme.onSecondaryContainer,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (biografia != null && biografia.trim().isNotEmpty) ...[
            const SizedBox(height: 18),
            Divider(height: 1, color: theme.borderColor),
            const SizedBox(height: 14),
            Text(
              isEs ? 'Acerca del Especialista' : 'About the Specialist',
              style: theme.titleMd,
            ),
            const SizedBox(height: 6),
            Text(
              biografia.trim(),
              style: theme.bodyMd.copyWith(color: theme.secondaryText, height: 1.5),
            ),
          ],
          if (subSpecs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              isEs ? 'Subespecialidades y áreas de enfoque' : 'Subspecialties & focus areas',
              style: theme.labelLg,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: subSpecs.map((sub) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: theme.surfaceVariant,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Text(
                    sub,
                    style: theme.labelMd.copyWith(color: theme.primaryText),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSedesSection(FlutterFlowTheme theme, bool isEs) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isEs ? 'Consultorios y Sedes' : 'Clinics & Locations',
                style: theme.headlineMd.copyWith(fontSize: 18),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.surfaceVariant,
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  isEs ? '${_sedes.length} sede(s)' : '${_sedes.length} location(s)',
                  style: theme.labelSm.copyWith(
                    color: theme.secondaryText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_sedes.isEmpty)
            Text(
              isEs ? 'No hay sedes registradas para este doctor.' : 'No clinics registered for this doctor.',
              style: theme.bodyMd.copyWith(color: theme.secondaryText),
            )
          else
            ..._sedes.map((sede) {
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.primaryBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: theme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.apartment_rounded, color: theme.onPrimaryContainer, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sede.nombreSede ?? (isEs ? 'Sede Médica' : 'Medical Clinic'),
                            style: theme.titleMd.copyWith(fontSize: 14.5),
                          ),
                          if (sede.direccion != null && sede.direccion!.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(sede.direccion!.trim(), style: theme.bodySm),
                          ],
                        ],
                      ),
                    ),
                    if (sede.ciudad != null && sede.ciudad!.trim().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: theme.cardSurface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: theme.borderColor),
                        ),
                        child: Text(
                          sede.ciudad!.trim(),
                          style: theme.labelSm.copyWith(color: theme.primary),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 960;

    final nombre = _doctorUsuario?.nombre ?? widget.nombreDoctor ?? 'Doctor';
    final especialidad = _doctorInfo?.especialidad ?? widget.especialidadDoctor ?? (isEs ? 'Especialista' : 'Specialist');
    final fotoUrl = _doctorUsuario?.fotoUrl ?? widget.fotoUrlDoctor;
    final biografia = _doctorInfo?.biografia;
    final costo = _doctorInfo?.costoConsulta;

    final availabilityPanel = DoctorAvailabilitySlotsWidget(
      idDoctor: _resolvedDoctorId,
      sedes: _sedes,
      horarios: _horarios,
      duracionCitaMinutos: _doctorInfo?.duracionCitaMinutos ?? 30,
      limitePacientesDia: _doctorInfo?.limitePacientesDia ?? 15,
      onSeleccionarCita: ({required fechaHora, required idSede, required modalidadAtencion}) {
        _irAAgendarCita(fechaHora: fechaHora, idSede: idSede, modalidad: modalidadAtencion);
      },
    );

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardSurface,
            border: Border(bottom: BorderSide(color: theme.borderColor)),
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 12),
                  child: Row(
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.goNamed(HomeWidget.routeName);
                          }
                        },
                        icon: Icon(Icons.arrow_back_rounded, size: 18, color: theme.primaryText),
                        label: Text(
                          isEs ? 'Volver' : 'Back',
                          style: theme.labelLg.copyWith(color: theme.primaryText),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isEs ? 'Perfil del Especialista' : 'Specialist Profile',
                          overflow: TextOverflow.ellipsis,
                          style: theme.titleMd,
                        ),
                      ),
                      InkWell(
                        onTap: () => MyApp.of(context).setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark),
                        borderRadius: BorderRadius.circular(9999),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: theme.cardSurface,
                            shape: BoxShape.circle,
                            border: Border.all(color: theme.borderColor),
                          ),
                          child: Icon(
                            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                            size: 18,
                            color: isDark ? theme.warning : theme.secondaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _abrirModalCompartir,
                        icon: Icon(Icons.share_outlined, size: 16, color: theme.primary),
                        label: Text(
                          isEs ? (isDesktop ? 'Compartir perfil' : 'Compartir') : 'Share',
                          style: theme.labelMd.copyWith(color: theme.primary),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: theme.borderColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const SkeletonDoctorProfile()
          : SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24 : 16,
                vertical: isDesktop ? 28 : 18,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: isDesktop
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 7,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildDoctorHeaderCard(theme, isEs, nombre, especialidad, fotoUrl, costo, biografia),
                                  const SizedBox(height: 20),
                                  _buildSedesSection(theme, isEs),
                                ],
                              ),
                            ),
                            const SizedBox(width: 24),
                            Expanded(
                              flex: 5,
                              child: availabilityPanel,
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildDoctorHeaderCard(theme, isEs, nombre, especialidad, fotoUrl, costo, biografia),
                            const SizedBox(height: 16),
                            availabilityPanel,
                            const SizedBox(height: 16),
                            _buildSedesSection(theme, isEs),
                            const SizedBox(height: 40),
                          ],
                        ),
                ),
              ),
            ),
    );
  }
}
