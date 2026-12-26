import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/doctors_service.dart';
import '../../../services/i18n_service.dart';

/// Tarjeta de presentación individual de un paciente en el listado del doctor.
class DoctorPatientCard extends StatelessWidget {
  final UsuariosRow paciente;
  final bool esPreferencial;
  final int totalConsultas;
  final DateTime? ultimaCita;
  final VoidCallback onTap;

  const DoctorPatientCard({
    super.key,
    required this.paciente,
    required this.esPreferencial,
    required this.totalConsultas,
    required this.ultimaCita,
    required this.onTap,
  });

  bool get _esDoctor {
    final rol = (paciente.rol ?? '').toLowerCase().trim();
    return rol == 'doctor' || rol.contains('medico') || rol.contains('médico');
  }

  String get _prefijoDoctor {
    final isFemale =
        DoctorItem.isFemaleDoctor(paciente.genero, paciente.nombre ?? '');
    return isFemale ? 'Dra.' : 'Dr.';
  }

  String get _displayNombre {
    final raw = (paciente.nombre ?? 'Paciente').trim();
    if (!_esDoctor) return raw;
    final clean = raw
        .replaceFirst(
            RegExp(r'^(dr\.|dra\.|doctor|doctora)\s+', caseSensitive: false),
            '')
        .trim();
    return '$_prefijoDoctor ${clean.isEmpty ? raw : clean}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final String ultimaCitaStr = ultimaCita != null
        ? DateFormat('dd/MM/yyyy').format(ultimaCita!)
        : (isEs ? 'Sin citas' : 'No visits');

    final String cedulaStr =
        (paciente.cedula != null && paciente.cedula!.trim().isNotEmpty)
            ? paciente.cedula!.trim()
            : 'S/C';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: esPreferencial
              ? theme.warning
              : (_esDoctor ? theme.primary : theme.borderColor),
          width: (esPreferencial || _esDoctor) ? 1.4 : 1.0,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildAvatar(theme),
              const SizedBox(width: 12),
              Expanded(child: _buildMainInfo(theme, isEs)),
              const SizedBox(width: 10),
              _buildSideDetailsColumn(theme, cedulaStr, ultimaCitaStr),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.secondaryText,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(FlutterFlowTheme theme) {
    final hasPhoto =
        paciente.fotoUrl != null && paciente.fotoUrl!.trim().isNotEmpty;
    return CircleAvatar(
      radius: 22,
      backgroundColor: theme.primaryContainer,
      backgroundImage: hasPhoto ? NetworkImage(paciente.fotoUrl!) : null,
      child: !hasPhoto
          ? Icon(
              _esDoctor
                  ? Icons.medical_services_outlined
                  : Icons.person_outline_rounded,
              size: 22,
              color: theme.onPrimaryContainer,
            )
          : null,
    );
  }

  Widget _buildMainInfo(FlutterFlowTheme theme, bool isEs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              _displayNombre,
              style: theme.titleMd,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (_esDoctor)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _prefijoDoctor,
                  style: theme.labelSm.copyWith(
                    fontSize: 10,
                    color: theme.onPrimaryContainer,
                  ),
                ),
              ),
            if (esPreferencial) _buildPreferencialBadge(theme, isEs),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            if (paciente.ciudadOrigen != null &&
                paciente.ciudadOrigen!.trim().isNotEmpty)
              _buildCiudadTag(theme),
            _buildConsultasTag(theme, isEs),
          ],
        ),
      ],
    );
  }

  Widget _buildSideDetailsColumn(
    FlutterFlowTheme theme,
    String cedula,
    String ultimaCitaStr,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.surfaceVariant,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.badge_outlined, size: 13, color: theme.secondaryText),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 92),
                child: Text(
                  cedula,
                  style: theme.labelMd.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.event_available_outlined,
                size: 13,
                color: ultimaCita != null ? theme.primary : theme.secondaryText,
              ),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 92),
                child: Text(
                  ultimaCitaStr,
                  style: theme.labelSm.copyWith(
                    color:
                        ultimaCita != null ? theme.primary : theme.secondaryText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreferencialBadge(FlutterFlowTheme theme, bool isEs) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: theme.warningContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: 11, color: theme.onWarningContainer),
          const SizedBox(width: 3),
          Text(
            isEs ? 'Preferencial' : 'Priority',
            style: theme.labelSm.copyWith(
              fontSize: 10,
              color: theme.onWarningContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCiudadTag(FlutterFlowTheme theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: theme.infoContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            paciente.esForaneo == true
                ? Icons.directions_car_outlined
                : Icons.location_on_outlined,
            size: 12,
            color: theme.onInfoContainer,
          ),
          const SizedBox(width: 3),
          Text(
            paciente.ciudadOrigen!,
            style: theme.labelSm.copyWith(
              fontSize: 10.5,
              color: theme.onInfoContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConsultasTag(FlutterFlowTheme theme, bool isEs) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: theme.secondaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.history_edu_outlined,
            size: 12,
            color: theme.onSecondaryContainer,
          ),
          const SizedBox(width: 3),
          Text(
            isEs
                ? '$totalConsultas ${totalConsultas == 1 ? 'consulta' : 'consultas'}'
                : '$totalConsultas ${totalConsultas == 1 ? 'visit' : 'visits'}',
            style: theme.labelSm.copyWith(
              fontSize: 10.5,
              color: theme.onSecondaryContainer,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
