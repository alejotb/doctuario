import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';

/// Barra de filtros y ordenamiento para el listado de pacientes del médico.
class PatientFilterBar extends StatelessWidget {
  final String filtroActivo;
  final ValueChanged<String> onFiltroActivoChanged;
  final String ordenSeleccionado;
  final ValueChanged<String> onOrdenChanged;
  final DateTimeRange? filtroRangoFechas;
  final VoidCallback onSelectRangoFechas;
  final VoidCallback onClearRangoFechas;
  final int totalPacientes;

  const PatientFilterBar({
    super.key,
    required this.filtroActivo,
    required this.onFiltroActivoChanged,
    required this.ordenSeleccionado,
    required this.onOrdenChanged,
    required this.filtroRangoFechas,
    required this.onSelectRangoFechas,
    required this.onClearRangoFechas,
    required this.totalPacientes,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildSortMenu(context, theme, isEs),
          _buildDateFilterChip(context, theme, isEs),
          const SizedBox(width: 8),
          _buildCategoryChip(
            theme: theme,
            label: isEs ? 'Todos ($totalPacientes)' : 'All ($totalPacientes)',
            valor: 'todos',
          ),
          const SizedBox(width: 6),
          _buildCategoryChip(
            theme: theme,
            label: isEs ? 'Preferenciales' : 'Priority',
            valor: 'preferenciales',
          ),
          const SizedBox(width: 6),
          _buildCategoryChip(
            theme: theme,
            label: isEs ? 'Foráneos' : 'Out-of-town',
            valor: 'foraneos',
          ),
        ],
      ),
    );
  }

  Widget _buildSortMenu(
      BuildContext context, FlutterFlowTheme theme, bool isEs) {
    final Map<String, String> labels = {
      'alfabetico_asc': isEs ? 'Nombre (A–Z)' : 'Name (A–Z)',
      'alfabetico_desc': isEs ? 'Nombre (Z–A)' : 'Name (Z–A)',
      'cedula': isEs ? 'N.º Cédula' : 'ID Number',
      'ultima_cita': isEs ? 'Última cita' : 'Last visit',
    };

    return PopupMenuButton<String>(
      color: theme.cardSurface,
      initialValue: ordenSeleccionado,
      tooltip: isEs ? 'Ordenar pacientes' : 'Sort patients',
      onSelected: onOrdenChanged,
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'alfabetico_asc',
          child: Row(
            children: [
              const Icon(Icons.sort_by_alpha_rounded, size: 17),
              const SizedBox(width: 8),
              Text(isEs ? 'Nombre (A–Z)' : 'Name (A–Z)', style: theme.bodyMd),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'alfabetico_desc',
          child: Row(
            children: [
              const Icon(Icons.sort_by_alpha_rounded, size: 17),
              const SizedBox(width: 8),
              Text(isEs ? 'Nombre (Z–A)' : 'Name (Z–A)', style: theme.bodyMd),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'cedula',
          child: Row(
            children: [
              const Icon(Icons.badge_outlined, size: 17),
              const SizedBox(width: 8),
              Text(isEs ? 'Número de cédula' : 'ID number', style: theme.bodyMd),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'ultima_cita',
          child: Row(
            children: [
              const Icon(Icons.calendar_month_outlined, size: 17),
              const SizedBox(width: 8),
              Text(isEs ? 'Última cita (reciente)' : 'Last visit (recent)',
                  style: theme.bodyMd),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: theme.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.swap_vert_rounded, size: 16, color: theme.primary),
            const SizedBox(width: 5),
            Text(
              labels[ordenSeleccionado] ?? (isEs ? 'Ordenar' : 'Sort'),
              style: theme.labelMd,
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down_rounded,
                size: 18, color: theme.secondaryText),
          ],
        ),
      ),
    );
  }

  Widget _buildDateFilterChip(
      BuildContext context, FlutterFlowTheme theme, bool isEs) {
    final hasDateFilter = filtroRangoFechas != null;
    final labelText = hasDateFilter
        ? '${DateFormat('dd/MM').format(filtroRangoFechas!.start)} – ${DateFormat('dd/MM').format(filtroRangoFechas!.end)}'
        : (isEs ? 'Fecha de cita' : 'Visit date');

    return Container(
      margin: const EdgeInsets.only(left: 8),
      child: InkWell(
        onTap: onSelectRangoFechas,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: hasDateFilter ? theme.primaryContainer : theme.cardSurface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: hasDateFilter ? theme.primary : theme.borderColor,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.event_available_outlined,
                size: 15,
                color: hasDateFilter
                    ? theme.onPrimaryContainer
                    : theme.secondaryText,
              ),
              const SizedBox(width: 5),
              Text(
                labelText,
                style: theme.labelMd.copyWith(
                  color: hasDateFilter
                      ? theme.onPrimaryContainer
                      : theme.primaryText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (hasDateFilter) ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: onClearRangoFechas,
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: theme.onPrimaryContainer,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip({
    required FlutterFlowTheme theme,
    required String label,
    required String valor,
  }) {
    final activo = filtroActivo == valor;
    return InkWell(
      onTap: () => onFiltroActivoChanged(valor),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: activo ? theme.primary : theme.cardSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: activo ? theme.primary : theme.borderColor,
          ),
        ),
        child: Text(
          label,
          style: theme.labelMd.copyWith(
            color: activo ? theme.onPrimary : theme.primaryText,
          ),
        ),
      ),
    );
  }
}
