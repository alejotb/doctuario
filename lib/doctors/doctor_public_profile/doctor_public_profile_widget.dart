import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../flutter_flow/flutter_flow_util.dart';
import '../../appointments/request_appointment/request_appointment_widget.dart';
import '../../components/skeleton_shimmer.dart';
import '../../my_account/home/home_widget.dart';
import '../../services/doctors_service.dart';
import '../../services/i18n_service.dart';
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
                  style: GoogleFonts.mooli(fontSize: 17, fontWeight: FontWeight.bold, color: theme.primaryText),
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
              style: TextStyle(fontSize: 12.5, color: theme.secondaryText),
            ),
            const SizedBox(height: 16),
            ListTile(
              tileColor: const Color(0xFF10B981).withValues(alpha: theme.isDark ? 0.16 : 0.10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              leading: const CircleAvatar(
                backgroundColor: Color(0xFF10B981),
                child: Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 18),
              ),
              title: Text(isEs ? 'Enviar por WhatsApp' : 'Send via WhatsApp', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: theme.primaryText)),
              subtitle: Text(isEs ? 'Comparte sedes y horarios por chat' : 'Share clinics and schedules via chat', style: TextStyle(fontSize: 11, color: theme.secondaryText)),
              trailing: const Icon(Icons.chevron_right, color: Color(0xFF10B981)),
              onTap: () async {
                Navigator.pop(modalCtx);
                await DoctorShareHelper.compartirPorWhatsApp(texto);
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              tileColor: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.16 : 0.10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              leading: const CircleAvatar(
                backgroundColor: Color(0xFF0284C7),
                child: Icon(Icons.copy_rounded, color: Colors.white, size: 18),
              ),
              title: Text(isEs ? 'Copiar al Portapapeles' : 'Copy to Clipboard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: theme.primaryText)),
              subtitle: Text(isEs ? 'Copia los datos de atención para pegar donde desees' : 'Copy office details to paste anywhere', style: TextStyle(fontSize: 11, color: theme.secondaryText)),
              trailing: Icon(Icons.chevron_right, color: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7)),
              onTap: () async {
                Navigator.pop(modalCtx);
                await DoctorShareHelper.copiarAlPortapapeles(texto);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(isEs ? '📋 Perfil copiado al portapapeles.' : '📋 Profile copied to clipboard.'),
                    backgroundColor: const Color(0xFF0284C7),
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

  Widget _buildDoctorHeader(FlutterFlowTheme theme, bool isEs, String nombre, String especialidad, String? fotoUrl, double? costo) {
    final blueAccent = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: theme.isDark ? 0.18 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: theme.isDark
                        ? [const Color(0xFF0C4A6E), const Color(0xFF0369A1)]
                        : [const Color(0xFFE0F2FE), const Color(0xFFBAE6FD)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.35), width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: (fotoUrl != null && fotoUrl.isNotEmpty)
                      ? Image.network(
                          fotoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(Icons.person, size: 40, color: blueAccent),
                        )
                      : Icon(Icons.person, size: 40, color: blueAccent),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            isEs ? 'Dr(a). $nombre' : 'Dr. $nombre',
                            style: GoogleFonts.mooli(fontSize: 16.5, fontWeight: FontWeight.bold, color: theme.primaryText),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.verified_rounded, color: Color(0xFF0284C7), size: 17),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      especialidad,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: blueAccent),
                    ),
                    const SizedBox(height: 6),
                    if (costo != null && costo > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: theme.isDark ? 0.18 : 0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          isEs ? 'Consulta: \$${costo.toStringAsFixed(0)} USD' : 'Consultation: \$${costo.toStringAsFixed(0)} USD',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: theme.isDark ? const Color(0xFF34D399) : const Color(0xFF065F46),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
              side: BorderSide(color: const Color(0xFF0284C7).withValues(alpha: 0.5)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              minimumSize: const Size(double.infinity, 36),
            ),
            onPressed: _abrirModalCompartir,
            icon: const Icon(Icons.share_outlined, size: 15),
            label: Text(isEs ? 'Compartir perfil médico' : 'Share doctor profile', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildSedesSection(FlutterFlowTheme theme, bool isEs) {
    final blueAccent = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(isEs ? 'Consultorios y Sedes' : 'Clinics & Locations', style: GoogleFonts.mooli(fontSize: 15, fontWeight: FontWeight.bold, color: theme.primaryText)),
            Text(
              isEs ? '${_sedes.length} sede(s)' : '${_sedes.length} location(s)',
              style: TextStyle(fontSize: 11.5, color: theme.secondaryText),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_sedes.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.cardSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.borderColor),
            ),
            child: Text(
              isEs ? 'No hay sedes registradas para este doctor.' : 'No clinics registered for this doctor.',
              style: TextStyle(fontSize: 12, color: theme.secondaryText),
            ),
          )
        else
          ..._sedes.map((sede) {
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
                  const Icon(Icons.location_on_rounded, color: Color(0xFF0284C7), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sede.nombreSede ?? (isEs ? 'Sede Médica' : 'Medical Clinic'), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: theme.primaryText)),
                        if (sede.direccion != null && sede.direccion!.isNotEmpty)
                          Text(sede.direccion!, style: TextStyle(fontSize: 11.5, color: theme.secondaryText)),
                      ],
                    ),
                  ),
                  if (sede.ciudad != null)
                    Text(sede.ciudad!, style: TextStyle(fontSize: 11, color: blueAccent, fontWeight: FontWeight.w600)),
                ],
              ),
            );
          }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final nombre = _doctorUsuario?.nombre ?? widget.nombreDoctor ?? 'Doctor';
    final especialidad = _doctorInfo?.especialidad ?? widget.especialidadDoctor ?? (isEs ? 'Especialista' : 'Specialist');
    final fotoUrl = _doctorUsuario?.fotoUrl ?? widget.fotoUrlDoctor;
    final biografia = _doctorInfo?.biografia;
    final costo = _doctorInfo?.costoConsulta;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: AppBar(
        leading: IconButton(
          tooltip: isEs ? 'Volver' : 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.goNamed(HomeWidget.routeName);
            }
          },
        ),
        title: Text(isEs ? 'Perfil del Especialista' : 'Specialist Profile', style: GoogleFonts.mooli(fontWeight: FontWeight.bold, fontSize: 16)),
        elevation: 0.5,
        backgroundColor: theme.secondaryBackground,
        foregroundColor: theme.primaryText,
        actions: [
          IconButton(
            tooltip: isEs ? 'Compartir Perfil' : 'Share Profile',
            icon: Icon(Icons.share_rounded, color: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7)),
            onPressed: _abrirModalCompartir,
          ),
        ],
      ),
      body: _isLoading
          ? const SkeletonDoctorProfile()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDoctorHeader(theme, isEs, nombre, especialidad, fotoUrl, costo),
                  const SizedBox(height: 16),

                  if (biografia != null && biografia.trim().isNotEmpty) ...[
                    Text(isEs ? 'Acerca del Especialista' : 'About the Specialist', style: GoogleFonts.mooli(fontSize: 15, fontWeight: FontWeight.bold, color: theme.primaryText)),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.cardSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: theme.borderColor),
                      ),
                      child: Text(
                        biografia.trim(),
                        style: TextStyle(fontSize: 12.5, color: theme.secondaryText, height: 1.4),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // COMPONENTE VIVO DE DISPONIBILIDAD Y CUPOS (PRÓXIMOS 7 DÍAS)
                  DoctorAvailabilitySlotsWidget(
                    idDoctor: _resolvedDoctorId,
                    sedes: _sedes,
                    horarios: _horarios,
                    onSeleccionarCita: ({required fechaHora, required idSede, required modalidadAtencion}) {
                      _irAAgendarCita(fechaHora: fechaHora, idSede: idSede, modalidad: modalidadAtencion);
                    },
                  ),

                  const SizedBox(height: 20),
                  _buildSedesSection(theme, isEs),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }
}
