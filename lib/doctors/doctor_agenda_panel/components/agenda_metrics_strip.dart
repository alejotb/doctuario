import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';

/// Franja horizontal de métricas rápidas (KPIs) del día para el médico,
/// con selector rápido de sede (cuando hay más de una) e indicador de disponibilidad.
class AgendaMetricsStrip extends StatelessWidget {
  final List<CitasRow> citasDelDia;
  final List<ExamenesMedicosRow> examenesPendientes;
  final DateTime fechaSeleccionada;
  final bool isDesktop;
  final List<DoctorSedesRow> sedes;
  final String? sedeSeleccionadaId;
  final ValueChanged<String?>? onSedeChanged;

  const AgendaMetricsStrip({
    super.key,
    required this.citasDelDia,
    required this.examenesPendientes,
    required this.fechaSeleccionada,
    required this.isDesktop,
    this.sedes = const [],
    this.sedeSeleccionadaId,
    this.onSedeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final localeStr = isEs ? 'es' : 'en';
    final totalCitas = citasDelDia.length;
    final enEspera = citasDelDia
        .where((c) =>
            c.estado == 'pendiente' ||
            c.estado == 'en_sala' ||
            c.estado == 'en_espera')
        .length;
    final atendidos = citasDelDia
        .where((c) => c.estado == 'atendida' || c.estado == 'completada')
        .length;
    final pendientesExamenes = examenesPendientes.length;
    final hasCitaEnConsulta = citasDelDia.any((c) => c.estado == 'en_consulta');

    final items = [
      _buildMetricCard(
        theme: theme,
        title: isEs ? 'Citas programadas' : 'Scheduled today',
        value: '$totalCitas',
        subtitle: DateFormat('EEEE, d MMM', localeStr).format(fechaSeleccionada),
        icon: Icons.calendar_today_rounded,
        iconBg: theme.primaryContainer,
        iconFg: theme.onPrimaryContainer,
      ),
      _buildMetricCard(
        theme: theme,
        title: isEs ? 'En sala de espera' : 'In waiting room',
        value: '$enEspera',
        subtitle: isEs ? 'Pacientes pendientes' : 'Pending patients',
        icon: Icons.schedule_rounded,
        iconBg: theme.infoContainer,
        iconFg: theme.onInfoContainer,
      ),
      _buildMetricCard(
        theme: theme,
        title: isEs ? 'Atendidas hoy' : 'Seen today',
        value: '$atendidos',
        subtitle: totalCitas > 0
            ? '${((atendidos / totalCitas) * 100).toInt()}% ${isEs ? "de la jornada" : "of the day"}'
            : '0%',
        icon: Icons.check_circle_outline_rounded,
        iconBg: theme.successContainer,
        iconFg: theme.onSuccessContainer,
      ),
      _buildMetricCard(
        theme: theme,
        title: isEs ? 'Exámenes por revisar' : 'Exams to review',
        value: '$pendientesExamenes',
        subtitle: isEs ? 'Pendientes de revisión' : 'Pending review',
        icon: Icons.biotech_rounded,
        iconBg: pendientesExamenes > 0
            ? theme.warningContainer
            : theme.surfaceVariant,
        iconFg: pendientesExamenes > 0
            ? theme.onWarningContainer
            : theme.secondaryText,
        highlightWarning: pendientesExamenes > 0,
      ),
    ];

    final Widget metricsGrid = isDesktop
        ? Row(
            children: [
              for (int i = 0; i < items.length; i++) ...[
                Expanded(child: items[i]),
                if (i < items.length - 1) const SizedBox(width: 12),
              ],
            ],
          )
        : GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: items,
          );

    if (sedes.length <= 1) {
      return metricsGrid;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildStatusPill(theme, hasCitaEnConsulta, isEs),
              _buildSedePill(
                theme: theme,
                label: isEs ? 'Todas las sedes' : 'All clinics',
                selected: sedeSeleccionadaId == null,
                onTap: () => onSedeChanged?.call(null),
              ),
              ...sedes.map((s) {
                final selected = sedeSeleccionadaId == s.id;
                return _buildSedePill(
                  theme: theme,
                  label: s.nombreSede ?? (isEs ? 'Sede' : 'Clinic'),
                  selected: selected,
                  onTap: () => onSedeChanged?.call(s.id),
                );
              }),
            ],
          ),
        ),
        metricsGrid,
      ],
    );
  }

  Widget _buildSedePill({
    required FlutterFlowTheme theme,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? theme.primary : theme.cardSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? theme.primary : theme.borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.apartment_rounded,
              size: 14,
              color: selected ? theme.onPrimary : theme.secondaryText,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: theme.labelMd.copyWith(
                color: selected ? theme.onPrimary : theme.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusPill(
      FlutterFlowTheme theme, bool hasCitaEnConsulta, bool isEs) {
    final bg = hasCitaEnConsulta
        ? theme.primaryContainer
        : theme.successContainer;
    final fg = hasCitaEnConsulta
        ? theme.onPrimaryContainer
        : theme.onSuccessContainer;
    final dot = hasCitaEnConsulta ? theme.primary : theme.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            hasCitaEnConsulta
                ? (isEs ? 'En consulta' : 'In consultation')
                : (isEs ? 'Disponible' : 'Available'),
            style: theme.labelSm.copyWith(color: fg),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required FlutterFlowTheme theme,
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color iconBg,
    required Color iconFg,
    bool highlightWarning = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlightWarning ? theme.warningContainer : theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlightWarning ? theme.warning : theme.borderColor,
          width: highlightWarning ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: theme.labelSm.copyWith(
                    color: highlightWarning
                        ? theme.onWarningContainer
                        : theme.secondaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: theme.metricLg.copyWith(
                    color: highlightWarning
                        ? theme.onWarningContainer
                        : theme.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.bodySm.copyWith(
                    fontSize: 11.5,
                    color: highlightWarning
                        ? theme.onWarningContainer.withValues(alpha: 0.85)
                        : theme.secondaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: highlightWarning
                  ? theme.warning.withValues(alpha: theme.isDark ? 0.25 : 0.16)
                  : iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconFg, size: 20),
          ),
        ],
      ),
    );
  }
}
