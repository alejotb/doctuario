import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/doctor_subscription_service.dart';
import '/services/emergency_appointment_service.dart';
import '/services/i18n_service.dart';
import '/services/payment_proof_service.dart';
import '/doctors/doctor_agenda_panel/dialogs/appointment_studies_procedures_modal.dart';
import '/doctors/doctor_agenda_panel/dialogs/edit_vitals_dialog.dart';

/// Modal detallado para que las secretarias visualicen los datos principales
/// del paciente (nombre, teléfono, cédula, etc.) y ejecuten acciones sobre la cita.
class SecretaryPatientDetailModal extends StatelessWidget {
  final CitasRow cita;
  final UsuariosRow? paciente;
  final UsuariosRow doctorActual;
  final List<DoctorSedesRow> sedesDoctor;
  final void Function(CitasRow cita, String nuevoEstado) onCambiarEstado;
  final void Function(CitasRow cita) onMarcarLlegada;
  final VoidCallback? onActualizar;

  const SecretaryPatientDetailModal({
    super.key,
    required this.cita,
    required this.paciente,
    required this.doctorActual,
    required this.sedesDoctor,
    required this.onCambiarEstado,
    required this.onMarcarLlegada,
    this.onActualizar,
  });

  static Future<void> show(
    BuildContext context, {
    required CitasRow cita,
    required UsuariosRow? paciente,
    required UsuariosRow doctorActual,
    required List<DoctorSedesRow> sedesDoctor,
    required void Function(CitasRow cita, String nuevoEstado) onCambiarEstado,
    required void Function(CitasRow cita) onMarcarLlegada,
    VoidCallback? onActualizar,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => SecretaryPatientDetailModal(
        cita: cita,
        paciente: paciente,
        doctorActual: doctorActual,
        sedesDoctor: sedesDoctor,
        onCambiarEstado: onCambiarEstado,
        onMarcarLlegada: onMarcarLlegada,
        onActualizar: onActualizar,
      ),
    );
  }

  String _formatFechaNacimiento(DateTime? fn, bool isEs) {
    if (fn == null) return isEs ? 'No registrada' : 'Not recorded';
    final edad = DateTime.now().year - fn.year;
    return isEs
        ? '${fn.day}/${fn.month}/${fn.year} ($edad años)'
        : '${fn.day}/${fn.month}/${fn.year} ($edad yrs)';
  }

  Color _colorEstado(String estado) {
    switch (estado.toLowerCase()) {
      case 'en_espera':
        return const Color(0xFF0D9488);
      case 'en_consulta':
        return const Color(0xFF0284C7);
      case 'completada':
      case 'atendida':
        return const Color(0xFF16A34A);
      case 'ausente':
      case 'no_asistio':
      case 'cancelada':
        return const Color(0xFFE11D48);
      case 'confirmada':
        return const Color(0xFF4F46E5);
      default:
        return const Color(0xFF6366F1);
    }
  }

  String _nombreEstado(String estado, bool isEs) {
    switch (estado.toLowerCase()) {
      case 'en_espera':
        return isEs ? 'En Sala de Espera' : 'In Waiting Room';
      case 'en_consulta':
        return isEs ? 'En Consulta' : 'In Consultation';
      case 'completada':
      case 'atendida':
        return isEs ? 'Completada' : 'Completed';
      case 'ausente':
      case 'no_asistio':
        return isEs ? 'Ausente' : 'No-show';
      case 'cancelada':
        return isEs ? 'Cancelada' : 'Cancelled';
      case 'confirmada':
        return isEs ? 'Confirmada' : 'Confirmed';
      default:
        return isEs ? 'Solicitada / Pendiente' : 'Requested';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final hora = (cita.fechaHoraEstimadaActual ?? cita.fechaHora)?.toLocal();
    final horaStr = hora != null
        ? '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}'
        : '--:--';
    final fechaStr = hora != null ? DateFormat('EEEE d MMMM, yyyy', isEs ? 'es' : 'en').format(hora) : '';
    final estado = cita.estado ?? 'solicitada';
    final llegadaConfirmada = (cita.llegadaConfirmada ?? false) || estado == 'en_espera';
    final esEmergencia = cita.esEmergencia ?? false;
    final esForaneo = paciente?.esForaneo ?? false;
    final esEspecial = (cita.tratoEspecial ?? false) || (paciente?.esFamiliarMedico ?? false);

    final sedeNombre = sedesDoctor.isNotEmpty
        ? (sedesDoctor.firstWhere((s) => s.id == cita.idSede, orElse: () => sedesDoctor.first).nombreSede ?? (isEs ? 'Consultorio' : 'Clinic'))
        : (isEs ? 'Consultorio' : 'Clinic');

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor),
      ),
      backgroundColor: theme.cardSurface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 540),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Cabecera plana Stitch con datos principales y foto
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: theme.surfaceVariant.withValues(alpha: theme.isDark ? 0.55 : 0.45),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  border: Border(bottom: BorderSide(color: theme.borderColor)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: theme.primaryContainer,
                      backgroundImage: (paciente?.fotoUrl != null && paciente!.fotoUrl!.isNotEmpty)
                          ? NetworkImage(paciente!.fotoUrl!)
                          : null,
                      child: (paciente?.fotoUrl == null || paciente!.fotoUrl!.isEmpty)
                          ? Icon(Icons.person_outline_rounded, color: theme.onPrimaryContainer, size: 28)
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _colorEstado(estado).withValues(alpha: theme.isDark ? 0.22 : 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  _nombreEstado(estado, isEs),
                                  style: theme.labelSm.copyWith(
                                    color: _colorEstado(estado),
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              if (llegadaConfirmada) ...[
                                const SizedBox(width: 6),
                                Icon(Icons.check_circle, color: theme.success, size: 15),
                              ],
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            paciente?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
                            style: theme.headlineMd.copyWith(fontSize: 18),
                          ),
                          Text(
                            'Dr(a). ${(doctorActual.nombre ?? (isEs ? "Médico" : "Doctor")).trim()} · $sedeNombre',
                            style: theme.bodySm.copyWith(color: theme.secondaryText),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: theme.secondaryText),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // 2. Insignias especiales
              if (esEmergencia || esForaneo || esEspecial || cita.modalidadAtencion == 'orden_llegada')
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (esEmergencia) _buildPill(isEs ? 'Emergencia' : 'Emergency', theme.error, theme.isDark),
                      if (esEspecial) _buildPill(isEs ? 'Prioritario / Familiar' : 'Priority / Family', theme.warning, theme.isDark),
                      if (esForaneo) _buildPill(isEs ? 'Foráneo' : 'Out-of-town', theme.primary, theme.isDark),
                      if (cita.modalidadAtencion == 'orden_llegada') _buildPill(isEs ? 'Orden de llegada' : 'Walk-in', theme.secondary, theme.isDark),
                    ],
                  ),
                ),

              // 3. Bloque de Datos Personales (solo muestra campos disponibles)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEs ? 'Datos del paciente' : 'Patient information',
                      style: theme.titleMd,
                    ),
                    const SizedBox(height: 12),
                    _buildInfoTile(
                      theme,
                      Icons.badge_outlined,
                      isEs ? 'Cédula / Documento' : 'National ID',
                      (paciente?.cedula != null && paciente!.cedula!.trim().isNotEmpty)
                          ? paciente!.cedula!.trim()
                          : ((paciente?.esMenorSinCedula == true)
                              ? (isEs ? 'Menor de edad sin C.I.' : 'Minor without ID')
                              : (isEs ? 'Pendiente por registrar' : 'Pending registration')),
                    ),
                    _buildPhoneTile(context, theme, paciente?.telefono, isEs, sedeNombre, hora),
                    _buildInfoTile(
                      theme,
                      Icons.email_outlined,
                      isEs ? 'Correo electrónico' : 'Email',
                      (paciente?.email != null && paciente!.email!.trim().isNotEmpty)
                          ? paciente!.email!.trim()
                          : (isEs ? 'Pendiente por registrar' : 'Pending registration'),
                    ),
                    if (paciente?.fechaNacimiento != null)
                      _buildInfoTile(theme, Icons.cake_outlined, isEs ? 'Fecha de nacimiento' : 'Birth date', _formatFechaNacimiento(paciente?.fechaNacimiento, isEs)),
                    _buildInfoTile(
                      theme,
                      Icons.location_on_outlined,
                      isEs ? 'Ciudad de origen' : 'City',
                      (paciente?.ciudadOrigen != null && paciente!.ciudadOrigen!.trim().isNotEmpty)
                          ? paciente!.ciudadOrigen!.trim()
                          : (isEs ? 'Pendiente por registrar' : 'Pending registration'),
                    ),

                    const SizedBox(height: 14),
                    Divider(color: theme.borderColor),
                    const SizedBox(height: 10),

                    // 4. Datos de la Cita
                    Text(
                      isEs ? 'Detalle de la cita' : 'Appointment details',
                      style: theme.titleMd,
                    ),
                    const SizedBox(height: 12),
                    _buildInfoTile(theme, Icons.calendar_today_outlined, isEs ? 'Fecha y hora' : 'Date & time', '$fechaStr · $horaStr'),
                    _buildInfoTile(theme, Icons.location_city_outlined, isEs ? 'Consultorio / Sede' : 'Clinic', sedeNombre),
                    if (cita.motivo != null && cita.motivo!.trim().isNotEmpty)
                      _buildInfoTile(theme, Icons.notes_rounded, isEs ? 'Motivo / Síntomas' : 'Reason / Symptoms', cita.motivo!.trim()),

                    // 4.5 Verificación de Comprobante de Pago (Opcional)
                    if ((cita.comprobantePagoUrl != null && cita.comprobantePagoUrl!.trim().isNotEmpty) ||
                        (cita.referenciaPago != null && cita.referenciaPago!.trim().isNotEmpty) ||
                        cita.estadoPagoCita == 'por_verificar' ||
                        cita.estadoPagoCita == 'verificado' ||
                        cita.estadoPagoCita == 'rechazado') ...[
                      const SizedBox(height: 12),
                      Divider(color: theme.borderColor),
                      const SizedBox(height: 10),
                      _PaymentVerificationSection(
                        cita: cita,
                        isEs: isEs,
                        onActualizado: onActualizar,
                      ),
                    ],

                    const SizedBox(height: 18),

                    // 5. Botones de Acción Rápida
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (!llegadaConfirmada && estado != 'completada' && estado != 'cancelada')
                          ElevatedButton.icon(
                            onPressed: () {
                              onMarcarLlegada(cita);
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D9488),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.how_to_reg, size: 18),
                            label: Text(isEs ? 'Marcar Llegada a Sala' : 'Mark Arrival', style: const TextStyle(fontWeight: FontWeight.bold)),
                          )
                        else if (estado == 'en_espera')
                          ElevatedButton.icon(
                            onPressed: () {
                              onCambiarEstado(cita, 'en_consulta');
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0284C7),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.meeting_room_rounded, size: 18),
                            label: Text(isEs ? 'Pasar a Consultorio' : 'Pass to Doctor', style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        OutlinedButton.icon(
                          onPressed: () {
                            EditVitalsDialog.show(
                              context,
                              cita: cita,
                              idPaciente: cita.idPaciente,
                              onVitalsActualizados: () {
                                if (onActualizar != null) onActualizar!();
                              },
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.secondary,
                            side: BorderSide(color: theme.secondary.withValues(alpha: 0.45)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.monitor_heart_outlined, size: 18),
                          label: Text(isEs ? 'Signos Vitales' : 'Vital Signs', style: const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            AppointmentStudiesProceduresModal.show(
                              context,
                              cita: cita,
                              paciente: paciente,
                              idDoctor: doctorActual.id,
                              idUsuarioOperador: doctorActual.id,
                              onHorariosRecalculados: () {
                                if (onActualizar != null) onActualizar!();
                              },
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
                            side: BorderSide(color: const Color(0xFF0284C7).withValues(alpha: 0.45)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.biotech_rounded, size: 18),
                          label: Text(isEs ? 'Estudios & Tiempo' : 'Studies & Time', style: const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoTile(FlutterFlowTheme theme, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.secondaryText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 11, color: theme.secondaryText, fontWeight: FontWeight.w500)),
                Text(value, style: TextStyle(fontSize: 13.5, color: theme.primaryText, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneTile(BuildContext context, FlutterFlowTheme theme, String? tel, bool isEs, String sedeNombre, DateTime? hora) {
    final hasTel = tel != null && tel.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.phone_outlined, size: 18, color: theme.secondaryText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isEs ? 'Teléfono de Contacto' : 'Phone Number', style: TextStyle(fontSize: 11, color: theme.secondaryText, fontWeight: FontWeight.w500)),
                Text(hasTel ? tel : (isEs ? 'No registrado' : 'Not recorded'), style: TextStyle(fontSize: 13.5, color: theme.primaryText, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          if (hasTel)
            ElevatedButton.icon(
              onPressed: () {
                EmergencyAppointmentService().abrirWhatsAppAviso(
                  telefonoPaciente: tel,
                  nombrePaciente: paciente?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
                  nombreDoctor: doctorActual.nombre ?? 'Doctor',
                  nombreSede: sedeNombre,
                  nuevaHoraEstimada: hora ?? DateTime.now(),
                  minutosRetraso: cita.minutosRetrasoAcumulados ?? 0,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.chat, size: 14),
              label: const Text('WhatsApp', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }

  Widget _buildPill(String text, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: isDark ? 0.22 : 0.12), borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.bold)),
    );
  }
}

class _PaymentVerificationSection extends StatefulWidget {
  final CitasRow cita;
  final bool isEs;
  final VoidCallback? onActualizado;

  const _PaymentVerificationSection({
    required this.cita,
    required this.isEs,
    this.onActualizado,
  });

  @override
  State<_PaymentVerificationSection> createState() =>
      _PaymentVerificationSectionState();
}

class _PaymentVerificationSectionState
    extends State<_PaymentVerificationSection> {
  late String _estadoPago;
  bool _cargandoUrl = false;
  bool _procesando = false;

  @override
  void initState() {
    super.initState();
    _estadoPago = widget.cita.estadoPagoCita ?? 'sin_comprobante';
  }

  Future<void> _verComprobante() async {
    final path = widget.cita.comprobantePagoUrl;
    if (path == null || path.trim().isEmpty) return;
    setState(() => _cargandoUrl = true);
    try {
      final signedUrl = await PaymentProofService.instance
          .obtenerUrlFirmadaComprobante(path);
      if (!mounted) return;
      if (signedUrl == null || signedUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEs
                ? 'No se pudo obtener el enlace seguro del comprobante.'
                : 'Could not retrieve the secure receipt link.'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      final isPdf = path.toLowerCase().contains('.pdf');
      if (isPdf) {
        final uri = Uri.tryParse(signedUrl);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        return;
      }

      await showDialog(
        context: context,
        builder: (ctx) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.isEs ? 'Comprobante de Pago' : 'Payment Receipt',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: InteractiveViewer(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        signedUrl,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const SizedBox(
                            height: 240,
                            child: Center(child: CircularProgressIndicator()),
                          );
                        },
                        errorBuilder: (_, __, ___) => Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            widget.isEs
                                ? 'No se pudo renderizar la vista previa. Usa "Abrir en nueva pestaña" para verlo.'
                                : 'Could not render preview. Use "Open in new tab" to view it.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      final uri = Uri.tryParse(signedUrl);
                      if (uri != null) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      }
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(widget.isEs ? 'Abrir en nueva pestaña' : 'Open in new tab'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _cargandoUrl = false);
    }
  }

  Future<void> _cambiarEstadoPago(bool aprobar) async {
    if (DoctorSubscriptionService.instance.isReadOnly) {
      DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      return;
    }

    String? motivoRechazo;
    if (!aprobar) {
      final ctrl = TextEditingController();
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(widget.isEs ? 'Rechazar Comprobante' : 'Reject Receipt'),
          content: TextField(
            controller: ctrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: widget.isEs ? 'Motivo (opcional)' : 'Reason (optional)',
              hintText: widget.isEs
                  ? 'Ej. Referencia no localizada o monto incompleto'
                  : 'E.g. Reference not found or incomplete amount',
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(widget.isEs ? 'Cancelar' : 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
              ),
              child: Text(widget.isEs ? 'Rechazar' : 'Reject'),
            ),
          ],
        ),
      );
      if (confirmar != true) return;
      motivoRechazo = ctrl.text.trim();
    }

    setState(() => _procesando = true);
    try {
      final ok = await PaymentProofService.instance.verificarComprobanteCita(
        idCita: widget.cita.id,
        idPaciente: widget.cita.idPaciente,
        aprobar: aprobar,
        motivoRechazo: motivoRechazo,
      );
      if (!mounted) return;
      if (ok) {
        setState(() => _estadoPago = aprobar ? 'verificado' : 'rechazado');
        widget.onActualizado?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              aprobar
                  ? (widget.isEs
                      ? '✅ Comprobante verificado y paciente notificado.'
                      : '✅ Receipt verified and patient notified.')
                  : (widget.isEs
                      ? '⚠️ Comprobante marcado como observado/rechazado.'
                      : '⚠️ Receipt marked as rejected.'),
            ),
            backgroundColor:
                aprobar ? const Color(0xFF059669) : const Color(0xFFD97706),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEs
                ? 'No se pudo actualizar el estado del comprobante.'
                : 'Could not update receipt status.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final colorEstado = _estadoPago == 'verificado'
        ? const Color(0xFF059669)
        : (_estadoPago == 'rechazado'
            ? const Color(0xFFE11D48)
            : const Color(0xFFD97706));
    final textoEstado = _estadoPago == 'verificado'
        ? (widget.isEs ? 'PAGO VERIFICADO' : 'PAYMENT VERIFIED')
        : (_estadoPago == 'rechazado'
            ? (widget.isEs ? 'COMPROBANTE RECHAZADO' : 'RECEIPT REJECTED')
            : (widget.isEs ? 'POR VERIFICAR' : 'PENDING REVIEW'));

    final tieneArchivo = widget.cita.comprobantePagoUrl != null &&
        widget.cita.comprobantePagoUrl!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorEstado.withValues(alpha: theme.isDark ? 0.16 : 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorEstado.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.receipt_long_rounded, size: 18, color: colorEstado),
                  const SizedBox(width: 6),
                  Text(
                    widget.isEs ? 'Comprobante de Pago' : 'Payment Proof',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: theme.primaryText,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorEstado.withValues(alpha: theme.isDark ? 0.25 : 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  textoEstado,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: colorEstado,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.cita.metodoPago != null && widget.cita.metodoPago!.trim().isNotEmpty)
            Text(
              '${widget.isEs ? "Método" : "Method"}: ${widget.cita.metodoPago}',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: theme.secondaryText),
            ),
          if (widget.cita.referenciaPago != null && widget.cita.referenciaPago!.trim().isNotEmpty)
            Text(
              '${widget.isEs ? "Referencia" : "Reference"}: ${widget.cita.referenciaPago}',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: theme.primaryText),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (tieneArchivo)
                OutlinedButton.icon(
                  onPressed: _cargandoUrl ? null : _verComprobante,
                  icon: _cargandoUrl
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.visibility_outlined, size: 16),
                  label: Text(
                    widget.isEs ? 'Ver Captura' : 'View Receipt',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
                    side: BorderSide(color: const Color(0xFF0284C7).withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
              if (_estadoPago != 'verificado')
                ElevatedButton.icon(
                  onPressed: _procesando ? null : () => _cambiarEstadoPago(true),
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                  label: Text(
                    widget.isEs ? 'Verificar Pago' : 'Verify Payment',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              if (_estadoPago != 'rechazado')
                OutlinedButton.icon(
                  onPressed: _procesando ? null : () => _cambiarEstadoPago(false),
                  icon: const Icon(Icons.cancel_outlined, size: 16),
                  label: Text(
                    widget.isEs ? 'Rechazar' : 'Reject',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFE11D48),
                    side: BorderSide(color: const Color(0xFFE11D48).withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
