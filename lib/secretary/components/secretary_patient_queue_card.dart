import 'package:flutter/material.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/citas_service.dart';
import '/services/emergency_appointment_service.dart';
import '/services/i18n_service.dart';
import '/medical_records/patient_exams_widget.dart';
import '/doctors/doctor_agenda_panel/dialogs/edit_vitals_dialog.dart';

/// Tarjeta de gestión de paciente en la cola de la sala de espera para secretarias.
/// Permite gestionar estados, confirmar citas online ('por_confirmar'), registrar llegada ordenada y avisar demoras.
class SecretaryPatientQueueCard extends StatelessWidget {
  const SecretaryPatientQueueCard({
    super.key,
    required this.cita,
    required this.paciente,
    required this.doctorActual,
    required this.sedesDoctor,
    required this.onCambiarEstado,
    required this.onMarcarLlegada,
    this.onActualizar,
  });

  final CitasRow cita;
  final UsuariosRow? paciente;
  final UsuariosRow doctorActual;
  final List<DoctorSedesRow> sedesDoctor;
  final void Function(CitasRow cita, String nuevoEstado) onCambiarEstado;
  final void Function(CitasRow cita) onMarcarLlegada;
  final VoidCallback? onActualizar;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final hora = (cita.fechaHoraEstimadaActual ?? cita.fechaHora)?.toLocal();
    final durMin = cita.duracionMinutos ?? 30;
    final horaFin = hora?.add(Duration(minutes: durMin));
    final horaStr = (hora != null && horaFin != null)
        ? '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')} – ${horaFin.hour.toString().padLeft(2, '0')}:${horaFin.minute.toString().padLeft(2, '0')} ($durMin min)'
        : '--:--';

    final esEmergencia = cita.esEmergencia ?? false;
    final esForaneo = paciente?.esForaneo ?? false;
    final esEspecial = (cita.tratoEspecial ?? false) ||
        (paciente?.esFamiliarMedico ?? false);
    final rawEstado = CitaEstadoHelper.normalizar(cita.estado);
    final estadoValido = CitaEstadoHelper.esFinalizada(rawEstado)
        ? 'completada'
        : CitaEstadoHelper.esAusente(rawEstado)
            ? 'ausente'
            : [
                'por_confirmar',
                'confirmada',
                'solicitada',
                'en_espera',
                'en_consulta',
                'cancelada',
              ].contains(rawEstado)
                ? rawEstado
                : 'por_confirmar';

    final llegadaConfirmada =
        (cita.llegadaConfirmada ?? false) || estadoValido == 'en_espera';
    final horaLlegada = cita.horaLlegada?.toLocal();
    final ordenLlegada = cita.ordenLlegada ?? cita.posicionCola;
    final esPorConfirmar =
        estadoValido == 'por_confirmar' || estadoValido == 'solicitada';
    final esFinalizada = estadoValido == 'completada';
    final esAusente = estadoValido == 'ausente';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: esEmergencia
              ? theme.error
              : esPorConfirmar
                  ? theme.warning
                  : llegadaConfirmada && !esFinalizada && !esAusente
                      ? theme.secondary
                      : theme.borderColor,
          width: esEmergencia ? 1.8 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 16,
                        color: esEmergencia
                            ? theme.error
                            : esPorConfirmar
                                ? theme.warning
                                : theme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          llegadaConfirmada && ordenLlegada != null
                              ? '${isEs ? "Llegada" : "Arrival"} #$ordenLlegada · $horaStr'
                              : (cita.turnoNumero != null
                                  ? '${isEs ? "Turno" : "Turn"} #${cita.turnoNumero} · $horaStr'
                                  : horaStr),
                          style: theme.labelLg.copyWith(
                            color: esEmergencia
                                ? theme.error
                                : esPorConfirmar
                                    ? theme.onWarningContainer
                                    : theme.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: theme.surfaceVariant.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: estadoValido,
                      dropdownColor: theme.cardSurface,
                      isDense: true,
                      style: theme.labelMd,
                      items: [
                        DropdownMenuItem(
                          value: 'por_confirmar',
                          child: Text(isEs ? 'Por confirmar' : 'Pending',
                              style:
                                  theme.labelMd.copyWith(color: theme.warning)),
                        ),
                        DropdownMenuItem(
                          value: 'confirmada',
                          child: Text(isEs ? 'Confirmada' : 'Confirmed',
                              style:
                                  theme.labelMd.copyWith(color: theme.success)),
                        ),
                        DropdownMenuItem(
                          value: 'solicitada',
                          child: Text(isEs ? 'Solicitada' : 'Requested',
                              style: theme.labelMd),
                        ),
                        DropdownMenuItem(
                          value: 'en_espera',
                          child: Text(isEs ? 'En sala de espera' : 'Waiting room',
                              style: theme.labelMd
                                  .copyWith(color: theme.secondary)),
                        ),
                        DropdownMenuItem(
                          value: 'en_consulta',
                          child: Text(
                              isEs ? 'En consultorio' : 'In consultation',
                              style:
                                  theme.labelMd.copyWith(color: theme.primary)),
                        ),
                        if (esFinalizada)
                          DropdownMenuItem(
                            value: 'completada',
                            child: Text(isEs ? 'Completada (Médico)' : 'Completed',
                                style: theme.labelMd
                                    .copyWith(color: theme.success)),
                          ),
                        DropdownMenuItem(
                          value: 'ausente',
                          child: Text(isEs ? 'Ausente' : 'No-show',
                              style:
                                  theme.labelMd.copyWith(color: theme.error)),
                        ),
                        DropdownMenuItem(
                          value: 'cancelada',
                          child: Text(isEs ? 'Cancelada' : 'Cancelled',
                              style:
                                  theme.labelMd.copyWith(color: theme.error)),
                        ),
                      ],
                      onChanged: esFinalizada
                          ? null
                          : (val) {
                              if (val != null) {
                                onCambiarEstado(cita, val);
                              }
                            },
                    ),
                  ),
                ),
              ],
            ),

            if (esPorConfirmar) ...[
              Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: theme.warningContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: theme.warning.withValues(alpha: 0.35)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.info_outline_rounded,
                            size: 17, color: theme.onWarningContainer),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            isEs
                                ? 'Cita pedida online. ¿Confirmar lugar en agenda?'
                                : 'Requested online. Confirm spot in schedule?',
                            style: theme.labelMd
                                .copyWith(color: theme.onWarningContainer),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.success,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            minimumSize: const Size(0, 32),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () =>
                              onCambiarEstado(cita, 'confirmada'),
                          child: Text(isEs ? 'Confirmar' : 'Approve',
                              style: theme.labelSm
                                  .copyWith(color: Colors.white)),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.error,
                            side: BorderSide(
                                color: theme.error.withValues(alpha: 0.45)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            minimumSize: const Size(0, 32),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () => onCambiarEstado(cita, 'cancelada'),
                          child: Text(isEs ? 'Rechazar' : 'Reject',
                              style:
                                  theme.labelSm.copyWith(color: theme.error)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 8),

            Text(
              paciente?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
              style: theme.titleMd,
            ),
            const SizedBox(height: 6),

            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (esPorConfirmar)
                  _badge(isEs ? 'Por confirmar' : 'Pending',
                      theme.warningContainer, theme.onWarningContainer),
                if (estadoValido == 'confirmada')
                  _badge(isEs ? 'Confirmada' : 'Confirmed',
                      theme.successContainer, theme.onSuccessContainer),
                if (esAusente)
                  _badge(isEs ? 'Ausente' : 'No-show', theme.errorContainer,
                      theme.onErrorContainer),
                if (llegadaConfirmada && !esFinalizada && !esAusente)
                  _badge(
                    horaLlegada != null
                        ? (isEs
                            ? 'Llegó${ordenLlegada != null ? " #$ordenLlegada" : ""} (${horaLlegada.hour.toString().padLeft(2, '0')}:${horaLlegada.minute.toString().padLeft(2, '0')})'
                            : 'Arrived${ordenLlegada != null ? " #$ordenLlegada" : ""} (${horaLlegada.hour.toString().padLeft(2, '0')}:${horaLlegada.minute.toString().padLeft(2, '0')})')
                        : (isEs
                            ? 'En sala${ordenLlegada != null ? " #$ordenLlegada" : ""}'
                            : 'Waiting${ordenLlegada != null ? " #$ordenLlegada" : ""}'),
                    theme.secondaryContainer,
                    theme.onSecondaryContainer,
                  ),
                if (esEmergencia)
                  _badge(isEs ? 'Emergencia' : 'Emergency',
                      theme.errorContainer, theme.onErrorContainer),
                if (esEspecial)
                  _badge(isEs ? 'Prioritario' : 'Priority',
                      theme.warningContainer, theme.onWarningContainer),
                if (esForaneo)
                  _badge(isEs ? 'Foráneo' : 'Out-of-town', theme.infoContainer,
                      theme.onInfoContainer),
                if (cita.modalidadAtencion == 'orden_llegada')
                  _badge(isEs ? 'Orden de llegada' : 'Walk-in',
                      theme.primaryContainer, theme.onPrimaryContainer),
              ],
            ),

            if ((cita.tipoExoneracion != null && cita.tipoExoneracion != 'ninguno') ||
                (paciente?.tipoExoneracion != null && paciente?.tipoExoneracion != 'ninguno')) ...[
              const SizedBox(height: 10),
              Builder(builder: (_) {
                final tipo = (cita.tipoExoneracion != null && cita.tipoExoneracion != 'ninguno')
                    ? cita.tipoExoneracion!
                    : (paciente?.tipoExoneracion ?? '');
                final monto = (cita.tipoExoneracion != null && cita.tipoExoneracion != 'ninguno')
                    ? cita.montoExoneracion
                    : paciente?.montoExoneracion;

                String textoExo;
                if (tipo == 'exonerado' || (tipo == 'porcentaje' && (monto ?? 0) >= 100)) {
                  textoExo = isEs
                      ? 'Paciente exonerado por el médico (Sin cobro de consulta)'
                      : 'Fee waived by doctor (No consultation charge)';
                } else if (tipo == 'porcentaje' && monto != null) {
                  textoExo = isEs
                      ? 'Descuento autorizado: ${monto.toStringAsFixed(0)}% sobre tarifa'
                      : 'Authorized discount: ${monto.toStringAsFixed(0)}% off fee';
                } else if (tipo == 'monto_fijo' && monto != null) {
                  textoExo = isEs
                      ? 'Monto especial autorizado: \$${monto.toStringAsFixed(2)}'
                      : 'Special fee authorized: \$${monto.toStringAsFixed(2)}';
                } else {
                  textoExo = isEs
                      ? 'Beneficio / exoneración autorizada por el médico'
                      : 'Benefit / fee waiver authorized by doctor';
                }

                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.successContainer,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.success.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified_outlined, size: 16, color: theme.onSuccessContainer),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          textoExo,
                          style: theme.labelMd.copyWith(color: theme.onSuccessContainer),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],

            Divider(height: 20, color: theme.borderColor),

            // Botones de acción rápida
            Row(
              children: [
                if (!llegadaConfirmada &&
                    !esFinalizada &&
                    !esAusente &&
                    estadoValido != 'cancelada' &&
                    !esPorConfirmar)
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.secondary,
                        foregroundColor: theme.onSecondary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.how_to_reg_outlined, size: 17),
                      label: Text(
                        isEs ? 'Marcar llegada' : 'Mark arrival',
                        style: theme.labelLg.copyWith(color: theme.onSecondary),
                      ),
                      onPressed: () => onMarcarLlegada(cita),
                    ),
                  )
                else if (estadoValido == 'en_espera')
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primary,
                        foregroundColor: theme.onPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.meeting_room_outlined, size: 17),
                      label: Text(
                        isEs ? 'Pasar a consultorio' : 'Pass to consultation',
                        style: theme.labelLg.copyWith(color: theme.onPrimary),
                      ),
                      onPressed: () => onCambiarEstado(cita, 'en_consulta'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),

            // Acciones secundarias: Signos Vitales, Subir Examen PDF y Notificación WhatsApp
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        icon: Icon(Icons.monitor_heart_outlined,
                            size: 17, color: theme.secondary),
                        label: Text(
                          isEs ? 'Signos vitales' : 'Vital signs',
                          style: theme.labelMd.copyWith(color: theme.secondary),
                        ),
                        onPressed: () {
                          EditVitalsDialog.show(
                            context,
                            cita: cita,
                            idPaciente: cita.idPaciente,
                            onVitalsActualizados: () => onActualizar?.call(),
                          );
                        },
                      ),
                      TextButton.icon(
                        icon: Icon(Icons.upload_file_outlined,
                            size: 17, color: theme.primary),
                        label: Text(
                          isEs ? 'Subir examen PDF' : 'Upload PDF study',
                          style: theme.labelMd.copyWith(color: theme.primary),
                        ),
                        onPressed: () {
                          if (cita.idPaciente != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PatientExamsWidget(
                                  idPaciente: cita.idPaciente!,
                                  nombrePaciente: paciente?.nombre,
                                  puedeSubir: true,
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
                if (paciente?.telefono != null && paciente!.telefono!.isNotEmpty)
                  IconButton(
                    tooltip: isEs ? 'Avisar por WhatsApp' : 'Notify via WhatsApp',
                    icon: Icon(Icons.chat_outlined, color: theme.success, size: 20),
                    style: IconButton.styleFrom(
                      backgroundColor: theme.successContainer.withValues(alpha: 0.6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      final sedeNombre = sedesDoctor.isNotEmpty
                          ? (sedesDoctor
                                  .firstWhere(
                                    (s) => s.id == cita.idSede,
                                    orElse: () => sedesDoctor.first,
                                  )
                                  .nombreSede ??
                              (isEs ? 'Consultorio' : 'Clinic'))
                          : (isEs ? 'Consultorio' : 'Clinic');

                      EmergencyAppointmentService().abrirWhatsAppAviso(
                        telefonoPaciente: paciente!.telefono!,
                        nombrePaciente: paciente?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
                        nombreDoctor: doctorActual.nombre ?? 'Doctor',
                        nombreSede: sedeNombre,
                        nuevaHoraEstimada: hora ?? DateTime.now(),
                        minutosRetraso: cita.minutosRetrasoAcumulados ?? 0,
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
