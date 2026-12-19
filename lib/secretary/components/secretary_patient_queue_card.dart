import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/emergency_appointment_service.dart';
import '/services/i18n_service.dart';
import '/medical_records/patient_exams_widget.dart';

/// Tarjeta de gestión de paciente en la cola de la sala de espera para secretarias.
/// Permite gestionar estados, confirmar citas online ('por_confirmar'), registrar llegada y avisar demoras.
class SecretaryPatientQueueCard extends StatelessWidget {
  const SecretaryPatientQueueCard({
    super.key,
    required this.cita,
    required this.paciente,
    required this.doctorActual,
    required this.sedesDoctor,
    required this.onCambiarEstado,
    required this.onMarcarLlegada,
  });

  final CitasRow cita;
  final UsuariosRow? paciente;
  final UsuariosRow doctorActual;
  final List<DoctorSedesRow> sedesDoctor;
  final void Function(CitasRow cita, String nuevoEstado) onCambiarEstado;
  final void Function(CitasRow cita) onMarcarLlegada;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final hora = cita.fechaHoraEstimadaActual ?? cita.fechaHora;
    final durMin = cita.duracionMinutos ?? 30;
    final horaFin = hora?.add(Duration(minutes: durMin));
    final horaStr = (hora != null && horaFin != null)
        ? '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')} – ${horaFin.hour.toString().padLeft(2, '0')}:${horaFin.minute.toString().padLeft(2, '0')} ($durMin min)'
        : '--:--';

    final esEmergencia = cita.esEmergencia ?? false;
    final esForaneo = paciente?.esForaneo ?? false;
    final esEspecial = (cita.tratoEspecial ?? false) ||
        (paciente?.esFamiliarMedico ?? false);
    final rawEstado = (cita.estado ?? 'solicitada').toLowerCase();
    final estadoValido = [
      'por_confirmar',
      'confirmada',
      'solicitada',
      'en_espera',
      'en_consulta',
      'completada',
      'cancelada'
    ].contains(rawEstado)
        ? rawEstado
        : 'solicitada';

    final llegadaConfirmada =
        (cita.llegadaConfirmada ?? false) || estadoValido == 'en_espera';
    final horaLlegada = cita.horaLlegada;
    final esPorConfirmar = estadoValido == 'por_confirmar';
    final amberFg = theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    final tealFg = theme.isDark ? const Color(0xFF2DD4BF) : Colors.teal.shade800;

    return Card(
      color: theme.cardSurface,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: esEmergencia
            ? const BorderSide(color: Colors.red, width: 2)
            : esPorConfirmar
                ? const BorderSide(color: Color(0xFFF59E0B), width: 1.5)
                : llegadaConfirmada && estadoValido != 'completada'
                    ? const BorderSide(color: Colors.teal, width: 1.5)
                    : BorderSide(color: theme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Fila de encabezado: Turno / Hora y selector de estado
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    cita.turnoNumero != null
                        ? '${isEs ? "Turno" : "Turn"} #${cita.turnoNumero} • $horaStr'
                        : '⏰ $horaStr',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: esEmergencia
                          ? Colors.red
                          : esPorConfirmar
                              ? amberFg
                              : tealFg,
                      fontSize: 13.5,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DropdownButton<String>(
                  value: estadoValido,
                  dropdownColor: theme.cardSurface,
                  underline: const SizedBox(),
                  items: [
                    DropdownMenuItem(
                      value: 'por_confirmar',
                      child: Text(isEs ? '⏳ Por Confirmar' : '⏳ Pending', style: TextStyle(color: amberFg, fontWeight: FontWeight.bold)),
                    ),
                    DropdownMenuItem(
                      value: 'confirmada',
                      child: Text(isEs ? '✅ Confirmada' : '✅ Confirmed', style: const TextStyle(color: Color(0xFF059669), fontWeight: FontWeight.bold)),
                    ),
                    DropdownMenuItem(
                      value: 'solicitada',
                      child: Text(isEs ? 'Solicitada' : 'Requested'),
                    ),
                    DropdownMenuItem(
                      value: 'en_espera',
                      child: Text(isEs ? 'En Sala de Espera' : 'Waiting Room'),
                    ),
                    DropdownMenuItem(
                      value: 'en_consulta',
                      child: Text(isEs ? 'En Consultorio' : 'In Consultation'),
                    ),
                    DropdownMenuItem(
                      value: 'completada',
                      child: Text(isEs ? 'Atendido' : 'Completed'),
                    ),
                    DropdownMenuItem(
                      value: 'cancelada',
                      child: Text(isEs ? 'Cancelada' : 'Cancelled'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      onCambiarEstado(cita, val);
                    }
                  },
                ),
              ],
            ),

            // Banner destacado para citas que requieren confirmación
            if (esPorConfirmar) ...[
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: theme.isDark ? 0.16 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 18, color: amberFg),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isEs
                            ? 'Cita pedida por paciente online. ¿Confirmar lugar en agenda?'
                            : 'Appointment requested online. Confirm spot in schedule?',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: amberFg),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: const Size(0, 30),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      onPressed: () => onCambiarEstado(cita, 'confirmada'),
                      child: Text(isEs ? 'Aprobar' : 'Approve', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: BorderSide(color: const Color(0xFFDC2626).withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: const Size(0, 30),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      onPressed: () => onCambiarEstado(cita, 'cancelada'),
                      child: Text(isEs ? 'Rechazar' : 'Reject', style: const TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
              ),
            ],

            // Nombre del Paciente
            Text(
              paciente?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
              style: GoogleFonts.mooli(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: theme.primaryText,
              ),
            ),
            const SizedBox(height: 6),

            // Insignias y etiquetas de estado
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (esPorConfirmar) _badge(isEs ? '⏳ POR CONFIRMAR' : '⏳ PENDING', amberFg, theme.isDark),
                if (estadoValido == 'confirmada') _badge(isEs ? '✅ CONFIRMADA' : '✅ CONFIRMED', const Color(0xFF059669), theme.isDark),
                if (llegadaConfirmada && estadoValido != 'completada')
                  _badge(
                    horaLlegada != null
                        ? (isEs
                            ? '🟢 EN SALA (${horaLlegada.hour.toString().padLeft(2, '0')}:${horaLlegada.minute.toString().padLeft(2, '0')})'
                            : '🟢 WAITING (${horaLlegada.hour.toString().padLeft(2, '0')}:${horaLlegada.minute.toString().padLeft(2, '0')})')
                        : (isEs ? '🟢 EN SALA DE ESPERA' : '🟢 IN WAITING ROOM'),
                    Colors.teal,
                    theme.isDark,
                  ),
                if (esEmergencia) _badge(isEs ? '🚨 EMERGENCIA' : '🚨 EMERGENCY', Colors.red, theme.isDark),
                if (esEspecial) _badge(isEs ? '⭐ ESPECIAL' : '⭐ PRIORITY', Colors.amber, theme.isDark),
                if (esForaneo) _badge(isEs ? '🚗 FORÁNEO' : '🚗 OUT-OF-TOWN', Colors.blue, theme.isDark),
                if (cita.modalidadAtencion == 'orden_llegada')
                  _badge(isEs ? '📋 ORDEN LLEGADA' : '📋 WALK-IN', Colors.purple, theme.isDark),
              ],
            ),
            if ((cita.tipoExoneracion != null && cita.tipoExoneracion != 'ninguno') ||
                (paciente?.tipoExoneracion != null && paciente?.tipoExoneracion != 'ninguno')) ...[
              const SizedBox(height: 8),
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
                      ? '💚 PACIENTE EXONERADO POR EL MÉDICO (Sin cobro de consulta)'
                      : '💚 FEE WAIVED BY DOCTOR (No consultation charge)';
                } else if (tipo == 'porcentaje' && monto != null) {
                  textoExo = isEs
                      ? '💲 DESCUENTO AUTORIZADO: ${monto.toStringAsFixed(0)}% sobre tarifa'
                      : '💲 AUTHORIZED DISCOUNT: ${monto.toStringAsFixed(0)}% off fee';
                } else if (tipo == 'monto_fijo' && monto != null) {
                  textoExo = isEs
                      ? '💲 MONTO ESPECIAL AUTORIZADO: \$${monto.toStringAsFixed(2)}'
                      : '💲 SPECIAL FEE AUTHORIZED: \$${monto.toStringAsFixed(2)}';
                } else {
                  textoExo = isEs
                      ? '💚 BENEFICIO / EXONERACIÓN AUTORIZADA POR EL MÉDICO'
                      : '💚 BENEFIT / FEE WAIVER AUTHORIZED BY DOCTOR';
                }

                final greenFg = theme.isDark ? const Color(0xFF34D399) : const Color(0xFF047857);
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: theme.isDark ? 0.18 : 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    textoExo,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: greenFg,
                    ),
                  ),
                );
              }),
            ],
            Divider(height: 16, color: theme.borderColor),

            // Botón de acción rápida: Marcar Llegada / Pasar a consultorio
            Row(
              children: [
                if (!llegadaConfirmada &&
                    estadoValido != 'completada' &&
                    estadoValido != 'cancelada' &&
                    !esPorConfirmar)
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00796B),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(
                        Icons.how_to_reg,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: Text(
                        isEs ? '📍 Marcar Llegada a Sala' : '📍 Mark Arrival',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: () => onMarcarLlegada(cita),
                    ),
                  )
                else if (estadoValido == 'en_espera')
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(
                        Icons.meeting_room,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: Text(
                        isEs ? '👨‍⚕️ Pasar a Consultorio' : '👨‍⚕️ Pass to Consultation',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: () => onCambiarEstado(cita, 'en_consulta'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            // Acciones secundarias: Subir Examen PDF y Notificación WhatsApp
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  icon: Icon(Icons.upload_file, size: 18, color: tealFg),
                  label: Text(
                    isEs ? 'Subir Examen PDF' : 'Upload PDF Study',
                    style: TextStyle(color: tealFg),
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
                if (paciente?.telefono != null &&
                    paciente!.telefono!.isNotEmpty)
                  IconButton(
                    tooltip: isEs ? 'Avisar WhatsApp' : 'Notify via WhatsApp',
                    icon: const Icon(Icons.chat, color: Colors.green),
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

  Widget _badge(String text, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
