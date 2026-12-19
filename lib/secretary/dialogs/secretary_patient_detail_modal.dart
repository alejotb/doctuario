import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '/backend/supabase/supabase.dart';
import '/services/doctor_subscription_service.dart';
import '/services/emergency_appointment_service.dart';
import '/services/i18n_service.dart';
import '/services/payment_proof_service.dart';
import '/doctors/doctor_agenda_panel/dialogs/appointment_studies_procedures_modal.dart';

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

  String _formatFechaNacimiento(DateTime? fn) {
    if (fn == null) return 'No registrada';
    final edad = DateTime.now().year - fn.year;
    return '${fn.day}/${fn.month}/${fn.year} ($edad años)';
  }

  Color _colorEstado(String estado) {
    switch (estado) {
      case 'en_espera':
        return const Color(0xFF0D9488);
      case 'en_consulta':
        return const Color(0xFF0284C7);
      case 'completada':
        return const Color(0xFF16A34A);
      case 'cancelada':
        return const Color(0xFFE11D48);
      case 'confirmada':
        return const Color(0xFF4F46E5);
      default:
        return const Color(0xFFD97706);
    }
  }

  String _nombreEstado(String estado, bool isEs) {
    switch (estado) {
      case 'en_espera':
        return isEs ? 'En Sala de Espera' : 'In Waiting Room';
      case 'en_consulta':
        return isEs ? 'En Consulta' : 'In Consultation';
      case 'completada':
        return isEs ? 'Completada' : 'Completed';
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
    final isEs = I18nService.instance.isSpanish;
    final hora = cita.fechaHoraEstimadaActual ?? cita.fechaHora;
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
        ? (sedesDoctor.firstWhere((s) => s.id == cita.idSede, orElse: () => sedesDoctor.first).nombreSede ?? 'Consultorio')
        : 'Consultorio';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 540),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Cabecera con datos principales y foto
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: const Color(0xFF0284C7),
                      backgroundImage: (paciente?.fotoUrl != null && paciente!.fotoUrl!.isNotEmpty)
                          ? NetworkImage(paciente!.fotoUrl!)
                          : null,
                      child: (paciente?.fotoUrl == null || paciente!.fotoUrl!.isEmpty)
                          ? const Icon(Icons.person, color: Colors.white, size: 32)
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
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _colorEstado(estado).withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: _colorEstado(estado)),
                                ),
                                child: Text(
                                  _nombreEstado(estado, isEs).toUpperCase(),
                                  style: TextStyle(
                                    color: _colorEstado(estado),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (llegadaConfirmada) ...[
                                const SizedBox(width: 6),
                                const Icon(Icons.check_circle, color: Color(0xFF34D399), size: 14),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            paciente?.nombre ?? 'Paciente',
                            style: GoogleFonts.mooli(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Dr(a). ${(doctorActual.nombre ?? "Médico").trim()} • $sedeNombre',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white70),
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
                    runSpacing: 4,
                    children: [
                      if (esEmergencia) _buildPill('🚨 EMERGENCIA', Colors.red),
                      if (esEspecial) _buildPill('⭐ TRATO ESPECIAL / FAMILIAR', Colors.amber.shade800),
                      if (esForaneo) _buildPill('🚗 FORÁNEO (VIAJA)', Colors.blue),
                      if (cita.modalidadAtencion == 'orden_llegada') _buildPill('📋 ORDEN DE LLEGADA', Colors.purple),
                    ],
                  ),
                ),

              // 3. Bloque de Datos Personales
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEs ? 'Datos del Paciente' : 'Patient Information',
                      style: GoogleFonts.mooli(fontSize: 14, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoTile(Icons.badge_outlined, isEs ? 'Cédula / Documento' : 'National ID', paciente?.cedula ?? 'No registrada'),
                    _buildPhoneTile(context, paciente?.telefono, isEs, sedeNombre, hora),
                    _buildInfoTile(Icons.email_outlined, isEs ? 'Correo Electrónico' : 'Email', paciente?.email ?? 'No registrado'),
                    _buildInfoTile(Icons.cake_outlined, isEs ? 'Fecha de Nacimiento' : 'Birth Date', _formatFechaNacimiento(paciente?.fechaNacimiento)),
                    _buildInfoTile(Icons.location_on_outlined, isEs ? 'Ciudad de Origen' : 'City', paciente?.ciudadOrigen ?? 'No registrada'),

                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 10),

                    // 4. Datos de la Cita
                    Text(
                      isEs ? 'Detalle de la Cita' : 'Appointment Details',
                      style: GoogleFonts.mooli(fontSize: 14, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoTile(Icons.calendar_today_outlined, isEs ? 'Fecha y Hora' : 'Date & Time', '$fechaStr • $horaStr'),
                    _buildInfoTile(Icons.location_city_rounded, isEs ? 'Consultorio / Sede' : 'Clinic', sedeNombre),
                    if (cita.motivo != null && cita.motivo!.trim().isNotEmpty)
                      _buildInfoTile(Icons.notes_rounded, isEs ? 'Motivo / Síntomas' : 'Reason / Symptoms', cita.motivo!.trim()),

                    // 4.5 Verificación de Comprobante de Pago (Opcional)
                    if ((cita.comprobantePagoUrl != null && cita.comprobantePagoUrl!.trim().isNotEmpty) ||
                        (cita.referenciaPago != null && cita.referenciaPago!.trim().isNotEmpty) ||
                        cita.estadoPagoCita == 'por_verificar' ||
                        cita.estadoPagoCita == 'verificado' ||
                        cita.estadoPagoCita == 'rechazado') ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 10),
                      _PaymentVerificationSection(
                        cita: cita,
                        isEs: isEs,
                        onActualizado: onActualizar,
                      ),
                    ],

                    const SizedBox(height: 18),

                    // 5. Botones de Acción Rápida
                    Row(
                      children: [
                        if (!llegadaConfirmada && estado != 'completada' && estado != 'cancelada')
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                onMarcarLlegada(cita);
                                Navigator.pop(context);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.how_to_reg, size: 18),
                              label: Text(isEs ? 'Marcar Llegada a Sala' : 'Mark Arrival', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          )
                        else if (estado == 'en_espera')
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                onCambiarEstado(cita, 'en_consulta');
                                Navigator.pop(context);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0284C7),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.meeting_room_rounded, size: 18),
                              label: Text(isEs ? 'Pasar a Consultorio' : 'Pass to Doctor', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        const SizedBox(width: 8),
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
                            foregroundColor: const Color(0xFF0284C7),
                            side: const BorderSide(color: Color(0xFFBAE6FD)),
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

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF64748B)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                Text(value, style: const TextStyle(fontSize: 13.5, color: Color(0xFF0F172A), fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneTile(BuildContext context, String? tel, bool isEs, String sedeNombre, DateTime? hora) {
    final hasTel = tel != null && tel.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.phone_outlined, size: 18, color: Color(0xFF64748B)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isEs ? 'Teléfono de Contacto' : 'Phone Number', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                Text(hasTel ? tel : 'No registrado', style: const TextStyle(fontSize: 13.5, color: Color(0xFF0F172A), fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          if (hasTel)
            ElevatedButton.icon(
              onPressed: () {
                EmergencyAppointmentService().abrirWhatsAppAviso(
                  telefonoPaciente: tel,
                  nombrePaciente: paciente?.nombre ?? 'Paciente',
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

  Widget _buildPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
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
          const SnackBar(
            content: Text('No se pudo obtener el enlace seguro del comprobante.'),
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
                      style: GoogleFonts.mooli(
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
                        errorBuilder: (_, __, ___) => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No se pudo renderizar la vista previa. Usa "Abrir enlace" para verlo.',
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
                    label: const Text('Abrir en nueva pestaña'),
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
          title: const Text('Rechazar Comprobante'),
          content: TextField(
            controller: ctrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Motivo (opcional)',
              hintText: 'Ej. Referencia no localizada o monto incompleto',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
              ),
              child: const Text('Rechazar'),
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
                  ? '✅ Comprobante verificado y paciente notificado.'
                  : '⚠️ Comprobante marcado como observado/rechazado.',
            ),
            backgroundColor:
                aprobar ? const Color(0xFF059669) : const Color(0xFFD97706),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo actualizar el estado del comprobante.'),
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
        color: colorEstado.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorEstado.withValues(alpha: 0.35)),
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
                    style: GoogleFonts.mooli(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorEstado.withValues(alpha: 0.14),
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
              'Método: ${widget.cita.metodoPago}',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
            ),
          if (widget.cita.referenciaPago != null && widget.cita.referenciaPago!.trim().isNotEmpty)
            Text(
              'Referencia: ${widget.cita.referenciaPago}',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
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
                    foregroundColor: const Color(0xFF0284C7),
                    side: const BorderSide(color: Color(0xFFBAE6FD)),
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
                    side: const BorderSide(color: Color(0xFFFECDD3)),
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
