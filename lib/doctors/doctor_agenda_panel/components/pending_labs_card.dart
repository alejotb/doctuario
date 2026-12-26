import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/ai_clinical_summary_service.dart';
import '../../../services/i18n_service.dart';

/// Tarjeta que muestra los resultados de exámenes de laboratorio e imagen pendientes de revisión y firma.
class PendingLabsCard extends StatelessWidget {
  final List<ExamenesMedicosRow> examenesPendientes;
  final Map<String, UsuariosRow> pacientesExamenesMap;
  final void Function(ExamenesMedicosRow examen, UsuariosRow? paciente)
      onRevisarExamen;

  const PendingLabsCard({
    super.key,
    required this.examenesPendientes,
    required this.pacientesExamenesMap,
    required this.onRevisarExamen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final locale = context.dateLocale;

    return Container(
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
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: examenesPendientes.isNotEmpty
                            ? theme.warningContainer
                            : theme.surfaceVariant,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.biotech_rounded,
                        color: examenesPendientes.isNotEmpty
                            ? theme.onWarningContainer
                            : theme.secondaryText,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        isEs
                            ? 'Resultados por revisar y firmar'
                            : 'Results to review & sign',
                        style: theme.titleMd,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: examenesPendientes.isNotEmpty
                      ? theme.warningContainer
                      : theme.surfaceVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${examenesPendientes.length} ${isEs ? "pendientes" : "pending"}',
                  style: theme.labelSm.copyWith(
                    color: examenesPendientes.isNotEmpty
                        ? theme.onWarningContainer
                        : theme.secondaryText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          Divider(height: 24, color: theme.borderColor),
          if (examenesPendientes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  isEs
                      ? 'No hay estudios médicos pendientes por revisar.'
                      : 'No pending medical studies to review.',
                  style: theme.bodySm,
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: examenesPendientes.length.clamp(0, 4),
              separatorBuilder: (_, __) =>
                  Divider(height: 16, color: theme.borderColor),
              itemBuilder: (context, index) {
                final ex = examenesPendientes[index];
                final pacienteEx = pacientesExamenesMap[ex.idPaciente];
                final fechaEntrega = ex.fechaEntrega ??
                    ex.createdAt.add(const Duration(days: 7));
                final badgeTiempo =
                    AiClinicalSummaryService.formatearTiempoRevision(
                        fechaEntrega);
                final badgeColor =
                    badgeTiempo['color'] as Color? ?? theme.secondaryText;

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                pacienteEx?.nombre ??
                                    (isEs ? 'Paciente' : 'Patient'),
                                style: theme.labelLg,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (ex.especialidad != null &&
                                  ex.especialidad!.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: theme.surfaceVariant,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    ex.especialidad!,
                                    style: theme.labelSm.copyWith(
                                      fontSize: 10,
                                      color: theme.primaryText,
                                    ),
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: theme.primaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  ex.tipoExamen ??
                                      (isEs ? 'Laboratorio' : 'Laboratory'),
                                  style: theme.labelSm.copyWith(
                                    fontSize: 10,
                                    color: theme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            ex.titulo ??
                                (isEs
                                    ? 'Hemograma / Estudio diagnóstico'
                                    : 'Complete Blood Count / Diagnostic Study'),
                            style: theme.bodySm,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.event_available_rounded,
                                      size: 13, color: theme.secondaryText),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${isEs ? "Entrega" : "Due"}: ${DateFormat('dd/MM/yyyy', locale).format(fechaEntrega)}',
                                    style: theme.bodySm.copyWith(
                                      fontSize: 11.5,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(
                                      alpha: theme.isDark ? 0.20 : 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.access_time_rounded,
                                        size: 11, color: badgeColor),
                                    const SizedBox(width: 3),
                                    Text(
                                      badgeTiempo['texto'] as String? ?? '',
                                      style: theme.labelSm.copyWith(
                                        fontSize: 10,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.primary,
                        backgroundColor: theme.cardSurface,
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        minimumSize: const Size(64, 34),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => onRevisarExamen(ex, pacienteEx),
                      child: Text(
                        isEs ? 'Revisar' : 'Review',
                        style: theme.labelMd.copyWith(color: theme.primary),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
