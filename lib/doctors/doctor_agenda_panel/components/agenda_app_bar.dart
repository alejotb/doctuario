import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '/backend/supabase/supabase.dart';
import '/components/user_profile_modal.dart';
import '/doctors/doctor_pacientes_list/doctor_pacientes_list_widget.dart';
import '/doctors/doctor_sedes_config/doctor_sedes_config_widget.dart';
import '/doctors/doctor_agenda_panel/dialogs/doctor_secretaries_modal.dart';
import '/doctors/components/doctor_support_dialog.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/doctors_service.dart';
import '/services/i18n_service.dart';

class AgendaAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AgendaAppBar({
    super.key,
    required this.idDoctor,
    required this.doctorNombre,
    this.doctorGenero,
    required this.sedes,
    required this.sedeSeleccionadaId,
    this.onSedeChanged,
    required this.hasCitaEnConsulta,
    required this.doctorPhotoUrl,
    required this.currentUserPhoto,
    required this.onNuevaCita,
    required this.onAvisarRetraso,
    required this.onIngresarUrgencia,
    required this.onRefresh,
    required this.onPerfilActualizado,
  });

  final String idDoctor;
  final String? doctorNombre;
  final String? doctorGenero;
  final List<DoctorSedesRow> sedes;
  final String? sedeSeleccionadaId;
  final ValueChanged<String?>? onSedeChanged;
  final bool hasCitaEnConsulta;
  final String? doctorPhotoUrl;
  final String currentUserPhoto;
  final VoidCallback onNuevaCita;
  final VoidCallback onAvisarRetraso;
  final VoidCallback onIngresarUrgencia;
  final VoidCallback onRefresh;
  final VoidCallback onPerfilActualizado;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  String _construirTituloDoctor(bool isEs) {
    final rawName = doctorNombre?.trim() ?? '';
    if (rawName.isEmpty) return isEs ? 'Portal Médico' : 'Doctor Portal';

    final isFemale = DoctorItem.isFemaleDoctor(doctorGenero, rawName);
    final prefix = isEs ? (isFemale ? 'Dra.' : 'Dr.') : 'Dr.';

    final cleaned = rawName
        .replaceAll(RegExp(r'^(dr\.|dra\.|doctor|doctora)\s+', caseSensitive: false), '')
        .trim();

    return '$prefix $cleaned';
  }

  Widget _buildDisponibilidadBadge(FlutterFlowTheme theme, bool isEs) {
    final accent = hasCitaEnConsulta ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    final fg = hasCitaEnConsulta
        ? (theme.isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
        : (theme.isDark ? const Color(0xFF34D399) : const Color(0xFF065F46));
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: theme.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: accent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            hasCitaEnConsulta
                ? (isEs ? 'En Consulta' : 'In Exam')
                : (isEs ? 'Disponible' : 'Available'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final accentTeal = theme.isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);
    final isMobile = MediaQuery.of(context).size.width < 768;

    final String defaultPortal = isEs ? 'Portal Clínico' : 'Clinical Portal';
    final String sedeNombre = sedeSeleccionadaId == null
        ? (sedes.length > 1
            ? (isEs ? 'Todas las Sedes' : 'All Locations')
            : (sedes.isNotEmpty ? sedes.first.nombreSede ?? defaultPortal : defaultPortal))
        : (sedes
                .firstWhere(
                  (s) => s.id == sedeSeleccionadaId,
                  orElse: () => sedes.first,
                )
                .nombreSede ??
            defaultPortal);

    final String doctorTitleFormatted = _construirTituloDoctor(isEs);
    final String subtitleText = sedeNombre;

    final String photoToShow = (doctorPhotoUrl != null && doctorPhotoUrl!.isNotEmpty)
        ? doctorPhotoUrl!
        : currentUserPhoto;

    if (isMobile) {
      return AppBar(
        centerTitle: false,
        titleSpacing: 4,
        backgroundColor: theme.secondaryBackground,
        foregroundColor: theme.primaryText,
        elevation: 0.5,
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.30), width: 1.0),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset('assets/images/doctuario_logo.png', width: 28, height: 28, fit: BoxFit.cover, filterQuality: FilterQuality.high),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                doctorTitleFormatted,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.mooli(fontSize: 14.5, fontWeight: FontWeight.bold, color: theme.primaryText),
              ),
            ),
            const SizedBox(width: 6),
            _buildDisponibilidadBadge(theme, isEs),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: isEs ? 'Opciones de Agenda' : 'Schedule Options',
            color: theme.cardSurface,
            icon: Icon(Icons.more_vert_rounded, color: accentBlue),
            onSelected: (val) async {
              switch (val) {
                case 'nueva_cita':
                  onNuevaCita();
                  break;
                case 'urgencia':
                  onIngresarUrgencia();
                  break;
                case 'retraso':
                  onAvisarRetraso();
                  break;
                case 'refresh':
                  onRefresh();
                  break;
                case 'sedes':
                  context.goNamed(DoctorSedesConfigWidget.routeName);
                  break;
                case 'pacientes':
                  context.goNamed(DoctorPacientesListWidget.routeName);
                  break;
                case 'secretarias':
                  DoctorSecretariesModal.show(context, idDoctor: idDoctor, sedes: sedes);
                  break;
                case 'perfil':
                  await UserProfileModal.show(context, isDoctorView: true);
                  onPerfilActualizado();
                  break;
                case 'soporte':
                  DoctorSupportDialog.show(
                    context,
                    idDoctor: idDoctor,
                    doctorNombre: doctorNombre ?? 'Doctor/a',
                  );
                  break;
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'nueva_cita',
                child: Row(
                  children: [
                    Icon(Icons.add_circle_outline, color: accentBlue, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Agendar Cita' : 'New Appointment', style: TextStyle(fontSize: 13, color: theme.primaryText)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'urgencia',
                child: Row(
                  children: [
                    const Icon(Icons.emergency, color: Colors.red, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Ingresar Urgencia' : 'Add Urgent Visit', style: TextStyle(fontSize: 13, color: theme.primaryText)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'retraso',
                child: Row(
                  children: [
                    const Icon(Icons.campaign, color: Colors.orange, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Avisar Retraso' : 'Notify Delay', style: TextStyle(fontSize: 13, color: theme.primaryText)),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'sedes',
                child: Row(
                  children: [
                    Icon(Icons.location_city_rounded, color: accentBlue, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Mis Sedes' : 'My Clinics', style: TextStyle(fontSize: 13, color: theme.primaryText)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'pacientes',
                child: Row(
                  children: [
                    Icon(Icons.people_alt_rounded, color: theme.secondaryText, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Mis Pacientes' : 'My Patients', style: TextStyle(fontSize: 13, color: theme.primaryText)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'secretarias',
                child: Row(
                  children: [
                    Icon(Icons.support_agent_rounded, color: accentTeal, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Mis Secretarias' : 'My Secretaries', style: TextStyle(fontSize: 13, color: theme.primaryText)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'refresh',
                child: Row(children: [Icon(Icons.refresh, size: 18, color: theme.secondaryText), const SizedBox(width: 10), Text(isEs ? 'Actualizar Agenda' : 'Refresh Schedule', style: TextStyle(fontSize: 13, color: theme.primaryText))]),
              ),
              PopupMenuItem(
                value: 'perfil',
                child: Row(children: [Icon(Icons.person_outline, size: 18, color: theme.secondaryText), const SizedBox(width: 10), Text(isEs ? 'Mi Perfil' : 'My Profile', style: TextStyle(fontSize: 13, color: theme.primaryText))]),
              ),
              PopupMenuItem(
                value: 'soporte',
                child: Row(children: [Icon(Icons.headset_mic_rounded, color: accentBlue, size: 18), const SizedBox(width: 10), Text(isEs ? 'Soporte y Ayuda' : 'Support & Help', style: TextStyle(fontSize: 13, color: theme.primaryText))]),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
      );
    }

    // Versión Desktop
    return AppBar(
      title: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: const Color(0xFF0284C7).withValues(alpha: 0.30),
                width: 1.0,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/doctuario_logo.png',
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Doc',
                    style: GoogleFonts.mooli(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: theme.primaryText,
                    ),
                  ),
                  Text(
                    'tuario',
                    style: GoogleFonts.mooli(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: accentBlue,
                    ),
                  ),
                ],
              ),
              if (sedes.length > 1 && onSedeChanged != null)
                PopupMenuButton<String?>(
                  tooltip: isEs ? 'Cambiar o filtrar sede' : 'Switch or filter clinic',
                  color: theme.cardSurface,
                  initialValue: sedeSeleccionadaId,
                  onSelected: onSedeChanged,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        subtitleText,
                        style: GoogleFonts.mooli(
                          fontSize: 10.5,
                          color: accentBlue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Icon(Icons.arrow_drop_down, size: 14, color: accentBlue),
                    ],
                  ),
                  itemBuilder: (ctx) => [
                    PopupMenuItem<String?>(
                      value: null,
                      child: Text(
                        isEs ? '🌐 Todas las Sedes' : '🌐 All Locations',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: theme.primaryText),
                      ),
                    ),
                    ...sedes.map(
                      (s) => PopupMenuItem<String?>(
                        value: s.id,
                        child: Text(s.nombreSede ?? (isEs ? 'Sede' : 'Clinic'), style: TextStyle(fontSize: 12, color: theme.primaryText)),
                      ),
                    ),
                  ],
                )
              else
                Text(
                  subtitleText,
                  style: GoogleFonts.mooli(
                    fontSize: 10.5,
                    color: theme.secondaryText,
                  ),
                ),
            ],
          ),
        ],
      ),
      backgroundColor: theme.secondaryBackground,
      foregroundColor: theme.primaryText,
      elevation: 0.5,
      actions: [
        _buildDisponibilidadBadge(theme, isEs),
        const SizedBox(width: 4),
        IconButton(
          tooltip: isEs ? 'Mis Sedes' : 'My Clinics',
          icon: Icon(Icons.location_city_rounded, color: accentBlue),
          onPressed: () => context.goNamed(DoctorSedesConfigWidget.routeName),
        ),
        IconButton(
          tooltip: isEs ? 'Mis Pacientes' : 'My Patients',
          icon: const Icon(Icons.people_alt_rounded),
          onPressed: () => context.goNamed(DoctorPacientesListWidget.routeName),
        ),
        IconButton(
          tooltip: isEs ? 'Mis Secretarias' : 'My Secretaries',
          icon: Icon(Icons.support_agent_rounded, color: accentTeal),
          onPressed: () {
            DoctorSecretariesModal.show(context, idDoctor: idDoctor, sedes: sedes);
          },
        ),
        IconButton(
          tooltip: isEs ? 'Agendar Cita' : 'New Appointment',
          icon: Icon(Icons.add_circle_outline_rounded, color: accentBlue),
          onPressed: onNuevaCita,
        ),
        IconButton(
          tooltip: isEs ? 'Avisar Retraso / Salida' : 'Notify Delay / Absence',
          icon: const Icon(Icons.campaign, color: Colors.orange),
          onPressed: onAvisarRetraso,
        ),
        IconButton(
          tooltip: isEs ? 'Ingresar Urgencia' : 'Add Urgent Visit',
          icon: const Icon(Icons.emergency, color: Colors.red),
          onPressed: onIngresarUrgencia,
        ),
        IconButton(
          tooltip: isEs ? 'Actualizar' : 'Refresh',
          icon: const Icon(Icons.refresh),
          onPressed: onRefresh,
        ),
        IconButton(
          tooltip: isEs ? 'Soporte y Ayuda' : 'Support & Help',
          icon: Icon(Icons.headset_mic_rounded, color: accentBlue),
          onPressed: () {
            DoctorSupportDialog.show(
              context,
              idDoctor: idDoctor,
              doctorNombre: doctorNombre ?? 'Doctor/a',
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12.0, left: 4.0),
          child: Builder(
            builder: (avatarContext) => InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () async {
                await UserProfileModal.show(avatarContext, isDoctorView: true);
                onPerfilActualizado();
              },
              child: Container(
                width: 36,
                height: 36,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.45),
                    width: 1.5,
                  ),
                ),
                child: photoToShow.isNotEmpty
                    ? Image.network(
                        photoToShow,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(Icons.person, size: 22),
                      )
                    : const Icon(Icons.person, size: 22),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
