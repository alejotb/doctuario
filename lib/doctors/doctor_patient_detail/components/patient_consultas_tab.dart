import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/citas_service.dart';
import '../../../services/i18n_service.dart';

/// Componente modular: Pestaña de Consultas y Citas médicas pasadas y programadas.
class PatientConsultasTab extends StatelessWidget {
  final List<CitasRow> citas;
  final Map<String, TriageConsultasRow> triageMap;
  final Map<String, UsuariosRow> doctoresMap;

  const PatientConsultasTab({
    super.key,
    required this.citas,
    required this.triageMap,
    required this.doctoresMap,
  });

  Widget _buildVitalMini(
      FlutterFlowTheme theme, IconData icon, String valor, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.surfaceVariant,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: theme.primary),
          const SizedBox(width: 4),
          Text(
            '$label: $valor',
            style: theme.labelSm.copyWith(color: theme.primaryText),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    if (citas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.calendar_month_outlined,
                  size: 48, color: theme.secondaryText),
              const SizedBox(height: 10),
              Text(
                isEs
                    ? 'No hay consultas registradas para este paciente.'
                    : 'No visits recorded for this patient.',
                style: theme.bodyMd.copyWith(color: theme.secondaryText),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: citas.length,
          itemBuilder: (context, index) {
            final c = citas[index];
            final fechaStr = c.fechaHora != null
                ? DateFormat('dd/MM/yyyy · hh:mm a')
                    .format(c.fechaHora!.toLocal())
                : (isEs ? 'Sin fecha' : 'No date');
            final doctor = doctoresMap[c.idDoctor];
            final triage = triageMap[c.id];
            final estado = CitaEstadoHelper.normalizar(c.estado);
            final esBorrador = c.esBorrador == true;

            Color badgeBg = theme.surfaceVariant;
            Color badgeFg = theme.secondaryText;
            String estadoTexto = isEs ? 'Pendiente' : 'Pending';

            if (CitaEstadoHelper.esFinalizada(estado)) {
              badgeBg = theme.successContainer;
              badgeFg = theme.onSuccessContainer;
              estadoTexto = isEs ? 'Completada' : 'Completed';
            } else if (estado == 'en_consulta' || esBorrador) {
              badgeBg = theme.primaryContainer;
              badgeFg = theme.onPrimaryContainer;
              estadoTexto =
                  esBorrador ? (isEs ? 'En borrador' : 'Draft') : (isEs ? 'En consulta' : 'In consultation');
            } else if (estado == 'confirmada' || estado == 'programada') {
              badgeBg = theme.primaryContainer;
              badgeFg = theme.onPrimaryContainer;
              estadoTexto = isEs ? 'Confirmada' : 'Confirmed';
            } else if (estado == 'en_espera') {
              badgeBg = theme.secondaryContainer;
              badgeFg = theme.onSecondaryContainer;
              estadoTexto = isEs ? 'En sala de espera' : 'Waiting room';
            } else if (estado == 'por_confirmar' || estado == 'solicitada') {
              badgeBg = theme.warningContainer;
              badgeFg = theme.onWarningContainer;
              estadoTexto = isEs ? 'Por confirmar' : 'Pending confirmation';
            } else if (CitaEstadoHelper.esAusente(estado)) {
              badgeBg = theme.errorContainer;
              badgeFg = theme.onErrorContainer;
              estadoTexto = isEs ? 'Ausente' : 'No-show';
            } else if (CitaEstadoHelper.esCanceladaORechazada(estado)) {
              badgeBg = theme.errorContainer;
              badgeFg = theme.onErrorContainer;
              estadoTexto = isEs ? 'Cancelada' : 'Cancelled';
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.cardSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        fechaStr,
                        style: theme.labelLg.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          estadoTexto,
                          style: theme.labelSm.copyWith(color: badgeFg),
                        ),
                      ),
                    ],
                  ),
                  if (doctor != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${isEs ? "Médico" : "Doctor"}: Dr(a). ${doctor.nombre}',
                      style: theme.bodySm,
                    ),
                  ],
                  if (c.motivo != null && c.motivo!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${isEs ? "Motivo" : "Reason"}: ${c.motivo}',
                      style: theme.bodyMd,
                    ),
                  ],
                  if (triage != null) ...[
                    Divider(height: 20, color: theme.borderColor),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (triage.nivelUrgencia != null)
                          _buildVitalMini(
                              theme,
                              Icons.priority_high_rounded,
                              triage.nivelUrgencia!,
                              isEs ? 'Urgencia' : 'Urgency'),
                        if (triage.requiereHospital == true)
                          _buildVitalMini(
                              theme,
                              Icons.local_hospital_outlined,
                              isEs ? 'Sí' : 'Yes',
                              isEs ? 'Hospitalización' : 'Hospitalization'),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
