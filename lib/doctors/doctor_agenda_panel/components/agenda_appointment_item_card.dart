import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/citas_service.dart';
import '../../../services/i18n_service.dart';

/// Tarjeta para renderizar una cita médica individual dentro de la cronología de la agenda.
/// Soporta estados: por_confirmar, en_espera, en_consulta, confirmada, atendida, ausente y cancelada.
class AgendaAppointmentItemCard extends StatelessWidget {
  final CitasRow cita;
  final UsuariosRow? paciente;
  final bool esSeleccionada;
  final VoidCallback onTap;
  final void Function(CitasRow cita, UsuariosRow? paciente) onEditarCita;
  final ValueChanged<CitasRow> onMarcarLlegada;
  final void Function(CitasRow cita, String nuevoEstado) onCambiarEstado;
  final void Function(CitasRow cita, UsuariosRow? paciente) onAbrirHistoria;
  final void Function(CitasRow cita, int minutosExtra) onExtenderDuracion;

  const AgendaAppointmentItemCard({
    super.key,
    required this.cita,
    required this.paciente,
    required this.esSeleccionada,
    required this.onTap,
    required this.onEditarCita,
    required this.onMarcarLlegada,
    required this.onCambiarEstado,
    required this.onAbrirHistoria,
    required this.onExtenderDuracion,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final hora = (cita.fechaHoraEstimadaActual ?? cita.fechaHora)?.toLocal();
    final horaStr = hora != null ? DateFormat('hh:mm a').format(hora) : '--:--';
    final duracion = cita.duracionMinutos ?? 30;
    final estado = CitaEstadoHelper.normalizar(cita.estado);
    final horaLlegadaLocal = cita.horaLlegada?.toLocal();
    final ordenLlegada = cita.ordenLlegada ?? cita.posicionCola;

    Color borderStatusColor = theme.outlineStrong;
    Color statusBg = theme.surfaceVariant;
    Color statusTextColor = theme.secondaryText;
    String statusLabel = isEs ? 'Programada' : 'Scheduled';

    if (estado == 'por_confirmar' || estado == 'solicitada') {
      borderStatusColor = theme.warning;
      statusBg = theme.warningContainer;
      statusTextColor = theme.onWarningContainer;
      statusLabel = isEs ? 'Por confirmar' : 'Pending approval';
    } else if (estado == 'en_consulta') {
      borderStatusColor = theme.primary;
      statusBg = theme.primaryContainer;
      statusTextColor = theme.onPrimaryContainer;
      statusLabel = isEs ? 'En consulta' : 'In consultation';
    } else if (estado == 'pendiente' ||
        estado == 'en_sala' ||
        estado == 'en_espera') {
      borderStatusColor = theme.secondary;
      statusBg = theme.secondaryContainer;
      statusTextColor = theme.onSecondaryContainer;
      statusLabel = isEs ? 'En sala' : 'Waiting';
    } else if (estado == 'confirmada') {
      borderStatusColor = theme.success;
      statusBg = theme.successContainer;
      statusTextColor = theme.onSuccessContainer;
      statusLabel = isEs ? 'Confirmada' : 'Confirmed';
    } else if (CitaEstadoHelper.esFinalizada(estado)) {
      borderStatusColor = theme.outlineStrong;
      statusBg = theme.surfaceVariant;
      statusTextColor = theme.secondaryText;
      statusLabel = isEs ? 'Completada' : 'Completed';
    } else if (CitaEstadoHelper.esAusente(estado)) {
      borderStatusColor = theme.error;
      statusBg = theme.errorContainer;
      statusTextColor = theme.onErrorContainer;
      statusLabel = isEs ? 'Ausente' : 'No-show';
    } else if (CitaEstadoHelper.esCanceladaORechazada(estado)) {
      borderStatusColor = theme.error;
      statusBg = theme.errorContainer;
      statusTextColor = theme.onErrorContainer;
      statusLabel = isEs ? 'Cancelada' : 'Cancelled';
    }

    final esPorConfirmar = estado == 'por_confirmar' || estado == 'solicitada';
    final esFinalizada = CitaEstadoHelper.esFinalizada(estado);
    final esAusente = CitaEstadoHelper.esAusente(estado);
    final esCancelada = CitaEstadoHelper.esCanceladaORechazada(estado);
    final llego = (cita.llegadaConfirmada ?? false) || estado == 'en_espera';

    final Color rowBg = esSeleccionada
        ? theme.primaryContainer.withValues(alpha: theme.isDark ? 0.35 : 0.45)
        : esPorConfirmar
            ? theme.warningContainer.withValues(alpha: theme.isDark ? 0.35 : 0.55)
            : (esFinalizada || esAusente
                ? theme.surfaceVariant.withValues(alpha: 0.45)
                : theme.cardSurface);

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: rowBg,
          border: Border(left: BorderSide(color: borderStatusColor, width: 4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 68,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        horaStr,
                        style: theme.labelMd.copyWith(
                          color: esFinalizada || esAusente
                              ? theme.secondaryText
                              : theme.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$duracion min',
                        style: theme.bodySm.copyWith(
                          fontSize: 11,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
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
                            paciente?.nombre ??
                                (isEs
                                    ? 'Paciente registrado'
                                    : 'Registered patient'),
                            style: theme.labelLg.copyWith(
                              color: theme.primaryText,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              statusLabel,
                              style: theme.labelSm.copyWith(
                                fontSize: 10.5,
                                color: statusTextColor,
                              ),
                            ),
                          ),
                          if (llego && !esFinalizada && !esAusente)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: theme.successContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle_rounded,
                                      size: 11,
                                      color: theme.onSuccessContainer),
                                  const SizedBox(width: 3),
                                  Text(
                                    horaLlegadaLocal != null
                                        ? '${isEs ? "Llegó" : "Arrived"}${ordenLlegada != null ? " #$ordenLlegada" : ""} (${DateFormat('HH:mm').format(horaLlegadaLocal)})'
                                        : '${isEs ? "En sala" : "Waiting"}${ordenLlegada != null ? " #$ordenLlegada" : ""}',
                                    style: theme.labelSm.copyWith(
                                      fontSize: 10,
                                      color: theme.onSuccessContainer,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (!esPorConfirmar &&
                              !esFinalizada &&
                              !esAusente &&
                              !esCancelada &&
                              estado != 'en_consulta')
                            InkWell(
                              onTap: () => onMarcarLlegada(cita),
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: theme.secondaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                      color: theme.secondary
                                          .withValues(alpha: 0.45)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.how_to_reg_rounded,
                                        size: 11,
                                        color: theme.onSecondaryContainer),
                                    const SizedBox(width: 3),
                                    Text(
                                      isEs ? 'Confirmar llegada' : 'Check in',
                                      style: theme.labelSm.copyWith(
                                        fontSize: 10,
                                        color: theme.onSecondaryContainer,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        cita.motivo ??
                            (isEs
                                ? 'Consulta médica general'
                                : 'General medical consultation'),
                        style: theme.bodySm,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (cita.esEmergencia == true ||
                          cita.esControl == true ||
                          cita.turnoNumero != null) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (cita.esEmergencia == true)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: theme.errorContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isEs ? 'Urgencia' : 'Emergency',
                                  style: theme.labelSm.copyWith(
                                    fontSize: 10,
                                    color: theme.onErrorContainer,
                                  ),
                                ),
                              ),
                            if (cita.esControl == true)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: theme.infoContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  cita.cobrarControl == false
                                      ? (isEs
                                          ? 'Control (Sin costo)'
                                          : 'Follow-up (Free)')
                                      : (isEs ? 'Control' : 'Follow-up'),
                                  style: theme.labelSm.copyWith(
                                    fontSize: 10,
                                    color: theme.onInfoContainer,
                                  ),
                                ),
                              ),
                            if (cita.turnoNumero != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: theme.surfaceVariant,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${isEs ? "Turno" : "Queue"} #${cita.turnoNumero}',
                                  style: theme.labelSm.copyWith(
                                    fontSize: 10,
                                    color: theme.primaryText,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  color: theme.cardSurface,
                  icon: Icon(Icons.more_vert_rounded,
                      size: 18, color: theme.secondaryText),
                  onSelected: (val) {
                    if (val == 'confirmar') {
                      onCambiarEstado(cita, 'confirmada');
                    } else if (val == 'rechazar') {
                      onCambiarEstado(cita, 'cancelada');
                    } else if (val == 'editar') {
                      onEditarCita(cita, paciente);
                    } else if (val == 'llegada') {
                      onMarcarLlegada(cita);
                    } else if (val == 'iniciar') {
                      onCambiarEstado(cita, 'en_consulta');
                    } else if (val == 'atendida') {
                      onAbrirHistoria(cita, paciente);
                    } else if (val == 'extender') {
                      onExtenderDuracion(cita, 15);
                    }
                  },
                  itemBuilder: (ctx) => [
                    if (esPorConfirmar) ...[
                      PopupMenuItem(
                        value: 'confirmar',
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_outline_rounded,
                                size: 16, color: theme.success),
                            const SizedBox(width: 8),
                            Text(
                              isEs
                                  ? 'Aprobar / Confirmar cita'
                                  : 'Confirm appointment',
                              style: theme.labelMd
                                  .copyWith(color: theme.success),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'rechazar',
                        child: Row(
                          children: [
                            Icon(Icons.cancel_outlined,
                                size: 16, color: theme.error),
                            const SizedBox(width: 8),
                            Text(
                              isEs
                                  ? 'Rechazar solicitud'
                                  : 'Reject appointment',
                              style: theme.bodyMd.copyWith(color: theme.error),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (!esPorConfirmar &&
                        !(cita.llegadaConfirmada ?? false) &&
                        estado != 'atendida' &&
                        estado != 'completada')
                      PopupMenuItem(
                        value: 'llegada',
                        child: Row(
                          children: [
                            Icon(Icons.how_to_reg_rounded,
                                size: 16, color: theme.secondary),
                            const SizedBox(width: 8),
                            Text(
                              isEs
                                  ? 'Marcar llegada a sala'
                                  : 'Mark arrival in waiting room',
                              style: theme.bodyMd,
                            ),
                          ],
                        ),
                      ),
                    if (estado != 'en_consulta' && !esPorConfirmar)
                      PopupMenuItem(
                        value: 'iniciar',
                        child: Text(
                          isEs
                              ? 'Llamar a consulta'
                              : 'Call patient / Start consultation',
                          style: theme.bodyMd,
                        ),
                      ),
                    PopupMenuItem(
                      value: 'atendida',
                      child: Text(
                        isEs
                            ? 'Ficha y receta (Finalizar)'
                            : 'Chart & prescription (Complete)',
                        style: theme.bodyMd,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'extender',
                      child: Text(
                        isEs ? 'Alargar +15 min' : 'Extend +15 min',
                        style: theme.bodyMd,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'editar',
                      child: Text(
                        isEs
                            ? 'Modificar cita / horario'
                            : 'Edit appointment / time',
                        style: theme.bodyMd,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // Botones de acción rápida si está Por Confirmar
            if (esPorConfirmar) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.warningContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.schedule_rounded,
                        size: 16, color: theme.onWarningContainer),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isEs
                            ? 'Solicitud en línea por confirmar'
                            : 'Online booking request',
                        style: theme.labelMd
                            .copyWith(color: theme.onWarningContainer),
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.success,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        minimumSize: const Size(0, 30),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                      onPressed: () => onCambiarEstado(cita, 'confirmada'),
                      icon: const Icon(Icons.check_rounded, size: 14),
                      label: Text(
                        isEs ? 'Confirmar' : 'Confirm',
                        style: theme.labelMd.copyWith(color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.onErrorContainer,
                        backgroundColor: theme.errorContainer,
                        side: BorderSide(
                            color: theme.error.withValues(alpha: 0.35)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        minimumSize: const Size(0, 30),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                      onPressed: () => onCambiarEstado(cita, 'cancelada'),
                      child: Text(
                        isEs ? 'Rechazar' : 'Reject',
                        style: theme.labelMd
                            .copyWith(color: theme.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
