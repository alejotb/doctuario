import 'package:flutter/material.dart';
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
    final bg = hasCitaEnConsulta ? theme.errorContainer : theme.successContainer;
    final fg = hasCitaEnConsulta ? theme.onErrorContainer : theme.onSuccessContainer;
    final dot = hasCitaEnConsulta ? theme.error : theme.success;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(
            hasCitaEnConsulta
                ? (isEs ? 'En consulta' : 'In exam')
                : (isEs ? 'Disponible' : 'Available'),
            style: theme.labelSm.copyWith(color: fg),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final isMobile = MediaQuery.of(context).size.width < 768;

    final String defaultPortal = isEs ? 'Portal Clínico' : 'Clinical Portal';
    final String sedeNombre = sedeSeleccionadaId == null
        ? (sedes.length > 1
            ? (isEs ? 'Todas las sedes' : 'All locations')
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
        backgroundColor: theme.cardSurface,
        foregroundColor: theme.primaryText,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: theme.borderColor),
        ),
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: theme.borderColor),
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
                style: theme.titleMd,
              ),
            ),
            const SizedBox(width: 6),
            _buildDisponibilidadBadge(theme, isEs),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: isEs ? 'Opciones de agenda' : 'Schedule options',
            color: theme.cardSurface,
            icon: Icon(Icons.more_vert_rounded, color: theme.primary),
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
                    Icon(Icons.add_circle_outline, color: theme.primary, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Agendar cita' : 'New appointment', style: theme.bodyMd),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'urgencia',
                child: Row(
                  children: [
                    Icon(Icons.emergency, color: theme.error, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Ingresar urgencia' : 'Add urgent visit', style: theme.bodyMd),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'retraso',
                child: Row(
                  children: [
                    Icon(Icons.campaign, color: theme.warning, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Avisar retraso' : 'Notify delay', style: theme.bodyMd),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'sedes',
                child: Row(
                  children: [
                    Icon(Icons.location_city_rounded, color: theme.primary, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Mis sedes' : 'My clinics', style: theme.bodyMd),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'pacientes',
                child: Row(
                  children: [
                    Icon(Icons.people_alt_rounded, color: theme.secondaryText, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Mis pacientes' : 'My patients', style: theme.bodyMd),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'secretarias',
                child: Row(
                  children: [
                    Icon(Icons.support_agent_rounded, color: theme.secondary, size: 18),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Mis secretarias' : 'My secretaries', style: theme.bodyMd),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'refresh',
                child: Row(children: [Icon(Icons.refresh, size: 18, color: theme.secondaryText), const SizedBox(width: 10), Text(isEs ? 'Actualizar agenda' : 'Refresh schedule', style: theme.bodyMd)]),
              ),
              PopupMenuItem(
                value: 'perfil',
                child: Row(children: [Icon(Icons.person_outline, size: 18, color: theme.secondaryText), const SizedBox(width: 10), Text(isEs ? 'Mi perfil' : 'My profile', style: theme.bodyMd)]),
              ),
              PopupMenuItem(
                value: 'soporte',
                child: Row(children: [Icon(Icons.headset_mic_rounded, color: theme.primary, size: 18), const SizedBox(width: 10), Text(isEs ? 'Soporte y ayuda' : 'Support & help', style: theme.bodyMd)]),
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
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.borderColor),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(7),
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
              Text('Doctuario', style: theme.headlineMd),
              if (sedes.length > 1 && onSedeChanged != null)
                PopupMenuButton<String?>(
                  tooltip: isEs ? 'Cambiar o filtrar sede' : 'Switch or filter clinic',
                  color: theme.cardSurface,
                  initialValue: sedeSeleccionadaId,
                  onSelected: onSedeChanged,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(subtitleText, style: theme.labelSm.copyWith(color: theme.primary)),
                      Icon(Icons.arrow_drop_down, size: 14, color: theme.primary),
                    ],
                  ),
                  itemBuilder: (ctx) => [
                    PopupMenuItem<String?>(
                      value: null,
                      child: Text(
                        isEs ? 'Todas las sedes' : 'All locations',
                        style: theme.labelMd,
                      ),
                    ),
                    ...sedes.map(
                      (s) => PopupMenuItem<String?>(
                        value: s.id,
                        child: Text(s.nombreSede ?? (isEs ? 'Sede' : 'Clinic'), style: theme.bodyMd),
                      ),
                    ),
                  ],
                )
              else
                Text(subtitleText, style: theme.bodySm.copyWith(fontSize: 11)),
            ],
          ),
        ],
      ),
      backgroundColor: theme.cardSurface,
      foregroundColor: theme.primaryText,
      elevation: 0,
      actions: [
        _buildDisponibilidadBadge(theme, isEs),
        const SizedBox(width: 4),
        IconButton(
          tooltip: isEs ? 'Mis sedes' : 'My clinics',
          icon: Icon(Icons.location_city_rounded, color: theme.primary),
          onPressed: () => context.goNamed(DoctorSedesConfigWidget.routeName),
        ),
        IconButton(
          tooltip: isEs ? 'Mis pacientes' : 'My patients',
          icon: const Icon(Icons.people_alt_rounded),
          onPressed: () => context.goNamed(DoctorPacientesListWidget.routeName),
        ),
        IconButton(
          tooltip: isEs ? 'Mis secretarias' : 'My secretaries',
          icon: Icon(Icons.support_agent_rounded, color: theme.secondary),
          onPressed: () {
            DoctorSecretariesModal.show(context, idDoctor: idDoctor, sedes: sedes);
          },
        ),
        IconButton(
          tooltip: isEs ? 'Agendar cita' : 'New appointment',
          icon: Icon(Icons.add_circle_outline_rounded, color: theme.primary),
          onPressed: onNuevaCita,
        ),
        IconButton(
          tooltip: isEs ? 'Avisar retraso / salida' : 'Notify delay / absence',
          icon: Icon(Icons.campaign, color: theme.warning),
          onPressed: onAvisarRetraso,
        ),
        IconButton(
          tooltip: isEs ? 'Ingresar urgencia' : 'Add urgent visit',
          icon: Icon(Icons.emergency, color: theme.error),
          onPressed: onIngresarUrgencia,
        ),
        IconButton(
          tooltip: isEs ? 'Actualizar' : 'Refresh',
          icon: const Icon(Icons.refresh),
          onPressed: onRefresh,
        ),
        IconButton(
          tooltip: isEs ? 'Soporte y ayuda' : 'Support & help',
          icon: Icon(Icons.headset_mic_rounded, color: theme.primary),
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
                    color: theme.borderColor,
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
