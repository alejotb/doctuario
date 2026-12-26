import 'package:flutter/material.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/doctor_vacation_service.dart';
import '../../../services/i18n_service.dart';

/// Componente de encabezado de la agenda: selector de semana, mes y tira de días hábiles.
/// Soporta visualización de días deshabilitados por vacaciones o indisponibilidad en gris,
/// no clickeables, optimizado de forma responsiva para evitar desbordamientos en móvil.
class AgendaCalendarHeader extends StatelessWidget {
  final String tituloMes;
  final String rangoSemanaStr;
  final DateTime inicioSemana;
  final DateTime fechaSeleccionada;
  final List<CitasRow> citasDeLaSemana;
  final Set<String> diasBloqueados;
  final String idDoctor;
  final VoidCallback onIrAHoy;
  final Function(int offset) onCambiarSemana;
  final Function(DateTime dia) onSeleccionarDia;
  final VoidCallback? onDiasBloqueadosActualizados;

  const AgendaCalendarHeader({
    super.key,
    required this.tituloMes,
    required this.rangoSemanaStr,
    required this.inicioSemana,
    required this.fechaSeleccionada,
    required this.citasDeLaSemana,
    this.diasBloqueados = const {},
    this.idDoctor = '',
    required this.onIrAHoy,
    required this.onCambiarSemana,
    required this.onSeleccionarDia,
    this.onDiasBloqueadosActualizados,
  });

  int _conteoCitasDia(DateTime dia) {
    return citasDeLaSemana.where((c) {
      final f = c.fechaHora;
      if (f == null) return false;
      return DateUtils.isSameDay(f, dia);
    }).length;
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    return Container(
      padding: const EdgeInsets.all(14),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEs ? 'Agenda médica' : 'Medical schedule',
                      style: theme.titleMd,
                    ),
                    Text(
                      '$rangoSemanaStr · ${isEs ? "Turno activo" : "Active shift"}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.bodySm.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(44, 30),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: onIrAHoy,
                    child: Text(
                      isEs ? 'Hoy' : 'Today',
                      style: theme.labelMd.copyWith(color: theme.primary),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.chevron_left_rounded,
                        size: 20, color: theme.primaryText),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    onPressed: () => onCambiarSemana(-1),
                  ),
                  IconButton(
                    icon: Icon(Icons.chevron_right_rounded,
                        size: 20, color: theme.primaryText),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    onPressed: () => onCambiarSemana(1),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    tituloMes,
                    style: theme.labelSm.copyWith(
                      color: theme.primaryText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
          Divider(height: 18, color: theme.borderColor),
          _buildWeekDayStrip(theme, isEs),
        ],
      ),
    );
  }

  Widget _buildWeekDayStrip(FlutterFlowTheme theme, bool isEs) {
    const diasEs = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    const diasEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Row(
      children: List.generate(7, (i) {
        final dia = inicioSemana.add(Duration(days: i));
        final esHoy = DateUtils.isSameDay(dia, DateTime.now());
        final esSeleccionado = DateUtils.isSameDay(dia, fechaSeleccionada);
        final esBloqueado =
            DoctorVacationService.estaBloqueado(dia, diasBloqueados);
        final count = _conteoCitasDia(dia);
        final idxDia = (dia.weekday - 1).clamp(0, 6);
        final nombreDia = isEs ? diasEs[idxDia] : diasEn[idxDia];

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.0),
            child: InkWell(
              onTap: esBloqueado ? null : () => onSeleccionarDia(dia),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: esBloqueado
                      ? theme.surfaceVariant
                      : (esSeleccionado
                          ? theme.primary
                          : (esHoy ? theme.primaryContainer : Colors.transparent)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: esBloqueado
                        ? theme.borderColor
                        : (esSeleccionado
                            ? theme.primary
                            : (esHoy
                                ? theme.primary.withValues(alpha: 0.4)
                                : Colors.transparent)),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      nombreDia,
                      style: theme.labelSm.copyWith(
                        fontSize: 10,
                        color: esBloqueado
                            ? theme.secondaryText.withValues(alpha: 0.65)
                            : (esSeleccionado
                                ? theme.onPrimary.withValues(alpha: 0.9)
                                : (esHoy
                                    ? theme.onPrimaryContainer
                                    : theme.secondaryText)),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${dia.day}',
                      style: theme.labelLg.copyWith(
                        fontWeight: FontWeight.w700,
                        color: esBloqueado
                            ? theme.secondaryText.withValues(alpha: 0.6)
                            : (esSeleccionado
                                ? theme.onPrimary
                                : (esHoy
                                    ? theme.onPrimaryContainer
                                    : theme.primaryText)),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (esBloqueado)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: theme.borderColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isEs ? 'Libre' : 'Off',
                          style: theme.labelSm.copyWith(
                            fontSize: 8.5,
                            color: theme.secondaryText,
                          ),
                        ),
                      )
                    else if (count > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: esSeleccionado
                              ? theme.onPrimary.withValues(alpha: 0.22)
                              : theme.successContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$count',
                          style: theme.labelSm.copyWith(
                            fontSize: 9.5,
                            color: esSeleccionado
                                ? theme.onPrimary
                                : theme.onSuccessContainer,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 14),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
