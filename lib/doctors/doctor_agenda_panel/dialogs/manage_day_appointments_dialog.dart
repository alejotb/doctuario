import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/appointment_cancellation_service.dart';
import '../../../services/i18n_service.dart';

/// Modal para que doctores o secretarias puedan cancelar o mover/reprogramar
/// todas las citas de un día determinado, especificando el motivo formal para los pacientes.
class ManageDayAppointmentsDialog extends StatefulWidget {
  final String idDoctor;
  final DateTime fecha;
  final List<CitasRow> citasDelDia;
  final VoidCallback onActualizado;

  const ManageDayAppointmentsDialog({
    super.key,
    required this.idDoctor,
    required this.fecha,
    required this.citasDelDia,
    required this.onActualizado,
  });

  static Future<void> show(
    BuildContext context, {
    required String idDoctor,
    required DateTime fecha,
    required List<CitasRow> citasDelDia,
    required VoidCallback onActualizado,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => ManageDayAppointmentsDialog(
        idDoctor: idDoctor,
        fecha: fecha,
        citasDelDia: citasDelDia,
        onActualizado: onActualizado,
      ),
    );
  }

  @override
  State<ManageDayAppointmentsDialog> createState() =>
      _ManageDayAppointmentsDialogState();
}

class _ManageDayAppointmentsDialogState
    extends State<ManageDayAppointmentsDialog> {
  int _modo = 0; // 0: Cancelar todas, 1: Reprogramar / Mover todas
  final _motivoCtrl = TextEditingController();
  DateTime? _fechaDestino;
  bool _procesando = false;

  final List<String> _motivosPredefinidos = [
    'Congreso / Capacitación Médica',
    'Imprevisto de Salud del Doctor',
    'Urgencia Médica en Quirófano',
    'Falla de Servicios en Consultorio',
    'Motivos Personales de Fuerza Mayor',
  ];

  @override
  void initState() {
    super.initState();
    _motivoCtrl.text = _motivosPredefinidos.first;
    _fechaDestino = widget.fecha.add(const Duration(days: 1));
  }

  @override
  void dispose() {
    _motivoCtrl.dispose();
    super.dispose();
  }

  List<CitasRow> get _citasActivas => widget.citasDelDia
      .where((c) =>
          c.estado != 'cancelada' &&
          c.estado != 'rechazada' &&
          c.estado != 'atendida' &&
          c.estado != 'completada')
      .toList();

  Future<void> _ejecutarAccion() async {
    final isEs = context.isEs;
    final motivo = _motivoCtrl.text.trim();
    if (motivo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEs
              ? 'Por favor especifica el motivo que recibirán los pacientes.'
              : 'Please specify the reason patients will receive.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_modo == 1 && _fechaDestino == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEs
              ? 'Selecciona la fecha de destino para mover las citas.'
              : 'Select the destination date to move appointments.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _procesando = true);

    try {
      if (_modo == 0) {
        // Cancelación masiva
        final total = await AppointmentCancellationService.instance.cancelarCitasDelDia(
          idDoctor: widget.idDoctor,
          fecha: widget.fecha,
          motivo: motivo,
        );

        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isEs
                  ? '✅ Se cancelaron $total citas y se notificó a los pacientes.'
                  : '✅ Cancelled $total appointment(s) and notified patients.'),
              backgroundColor: Colors.orange.shade800,
            ),
          );
        }
      } else {
        // Reprogramación masiva
        final total = await AppointmentCancellationService.instance.reprogramarCitasDelDia(
          idDoctor: widget.idDoctor,
          fechaOrigen: widget.fecha,
          fechaDestino: _fechaDestino!,
          motivo: motivo,
        );

        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isEs
                  ? '✅ Se movieron $total citas a la nueva fecha y se notificó a los pacientes.'
                  : '✅ Moved $total appointment(s) to the new date and notified patients.'),
              backgroundColor: Colors.teal,
            ),
          );
        }
      }

      widget.onActualizado();
    } catch (e) {
      if (mounted) {
        setState(() => _procesando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${isEs ? "Error al procesar" : "Error processing"}: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final localeStr = context.dateLocale;
    final fechaStr = isEs
        ? DateFormat('EEEE d \'de\' MMMM', 'es').format(widget.fecha)
        : DateFormat('EEEE, MMMM d', 'en').format(widget.fecha);
    final totalActivas = _citasActivas.length;
    final amberFg = theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E);

    return AlertDialog(
      backgroundColor: theme.cardSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      actionsPadding: const EdgeInsets.all(16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (_modo == 0 ? const Color(0xFFEF4444) : const Color(0xFF0284C7))
                  .withValues(alpha: theme.isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _modo == 0 ? Icons.event_busy_rounded : Icons.next_plan_rounded,
              color: _modo == 0 ? const Color(0xFFEF4444) : const Color(0xFF0284C7),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEs ? 'Ajustar Citas del Día' : 'Manage Day Appointments',
                  style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.bold, color: theme.primaryText),
                ),
                Text(
                  fechaStr,
                  style: TextStyle(fontSize: 12, color: theme.secondaryText),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              // Alerta de cantidad de citas
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: totalActivas > 0
                      ? const Color(0xFFF59E0B).withValues(alpha: theme.isDark ? 0.18 : 0.12)
                      : theme.surfaceTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: totalActivas > 0
                        ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
                        : theme.borderColor,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      totalActivas > 0 ? Icons.info_outline : Icons.check_circle_outline,
                      size: 20,
                      color: totalActivas > 0 ? amberFg : theme.secondaryText,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        totalActivas > 0
                            ? (isEs
                                ? 'Hay $totalActivas cita(s) activa(s) programada(s) para este día.'
                                : 'There are $totalActivas active appointment(s) scheduled for this day.')
                            : (isEs
                                ? 'No hay citas activas pendientes para este día.'
                                : 'No pending active appointments for this day.'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: totalActivas > 0 ? amberFg : theme.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Selector de tipo de acción
              Text(
                isEs ? 'Selecciona la acción para todas las citas:' : 'Select action for all appointments:',
                style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.bold, color: theme.primaryText),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildBotonModo(
                      theme: theme,
                      titulo: isEs ? 'Cancelar Todas' : 'Cancel All',
                      icono: Icons.cancel_outlined,
                      index: 0,
                      colorActivo: const Color(0xFFDC2626),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildBotonModo(
                      theme: theme,
                      titulo: isEs ? 'Mover de Fecha' : 'Reschedule All',
                      icono: Icons.sync_rounded,
                      index: 1,
                      colorActivo: const Color(0xFF0284C7),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Si es Mover de fecha, selector de fecha destino
              if (_modo == 1) ...[
                Text(
                  isEs ? 'Nueva fecha para reprogramar:' : 'New date to reschedule:',
                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.bold, color: theme.primaryText),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () async {
                    final sel = await showDatePicker(
                      context: context,
                      initialDate: _fechaDestino ?? DateTime.now().add(const Duration(days: 1)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 120)),
                    );
                    if (sel != null) {
                      setState(() => _fechaDestino = sel);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.borderColor),
                      borderRadius: BorderRadius.circular(10),
                      color: theme.surfaceTint,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _fechaDestino != null
                              ? DateFormat(isEs ? 'EEEE d \'de\' MMMM, yyyy' : 'EEEE, MMMM d, yyyy', localeStr).format(_fechaDestino!)
                              : (isEs ? 'Toca para seleccionar fecha' : 'Tap to select date'),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.primaryText),
                        ),
                        const Icon(Icons.calendar_today, size: 16, color: Color(0xFF0284C7)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Razón / Motivo para el paciente
              Text(
                isEs ? 'Motivo que se enviará a los pacientes:' : 'Reason to send to patients:',
                style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.bold, color: theme.primaryText),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _motivosPredefinidos.map((m) {
                  final isSel = _motivoCtrl.text == m;
                  return ChoiceChip(
                    label: Text(m, style: TextStyle(fontSize: 10.5, color: isSel ? Colors.white : theme.primaryText)),
                    selected: isSel,
                    backgroundColor: theme.surfaceTint,
                    selectedColor: _modo == 0 ? Colors.red.shade700 : const Color(0xFF0284C7),
                    onSelected: (val) {
                      if (val) setState(() => _motivoCtrl.text = m);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _motivoCtrl,
                maxLines: 2,
                style: TextStyle(fontSize: 12.5, color: theme.primaryText),
                decoration: InputDecoration(
                  hintText: isEs ? 'Detalla el motivo para los pacientes...' : 'Explain the reason for patients...',
                  hintStyle: TextStyle(fontSize: 12, color: theme.secondaryText),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _procesando ? null : () => Navigator.pop(context),
          child: Text(isEs ? 'Volver' : 'Cancel'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: _modo == 0 ? Colors.red.shade700 : const Color(0xFF0284C7),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          onPressed: (_procesando || totalActivas == 0) ? null : _ejecutarAccion,
          icon: _procesando
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Icon(_modo == 0 ? Icons.delete_sweep_rounded : Icons.check_circle_rounded, size: 18),
          label: Text(
            _modo == 0
                ? (isEs ? 'Confirmar Cancelación Masiva' : 'Confirm Bulk Cancellation')
                : (isEs ? 'Mover Citas a Nueva Fecha' : 'Move Appointments to Date'),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildBotonModo({
    required FlutterFlowTheme theme,
    required String titulo,
    required IconData icono,
    required int index,
    required Color colorActivo,
  }) {
    final activo = _modo == index;
    return InkWell(
      onTap: () => setState(() => _modo = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: activo ? colorActivo.withValues(alpha: theme.isDark ? 0.2 : 0.1) : theme.surfaceTint,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: activo ? colorActivo : theme.borderColor,
            width: activo ? 1.8 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, size: 16, color: activo ? colorActivo : theme.secondaryText),
            const SizedBox(width: 6),
            Text(
              titulo,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: activo ? FontWeight.bold : FontWeight.normal,
                color: activo ? colorActivo : theme.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
