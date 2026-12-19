import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/appointment_sync_service.dart';
import '../../../services/i18n_service.dart';
import '../../../components/skeleton_shimmer.dart';

/// Componente interactivo para mostrar la disponibilidad del doctor:
/// - Selector deslizante de los próximos 7 días.
/// - Modalidad 1: Barra de cupos restantes por día (Orden de llegada) sin turno estimado.
/// - Modalidad 2: Bloques horarios inteligentes con detección de duración y solapamientos.
class DoctorAvailabilitySlotsWidget extends StatefulWidget {
  final String idDoctor;
  final List<DoctorSedesRow> sedes;
  final List<HorariosDisponibilidadRow> horarios;
  final int limitePacientesDia;
  final int duracionCitaMinutos;
  final Function({
    required DateTime fechaHora,
    required String idSede,
    required String modalidadAtencion,
  }) onSeleccionarCita;

  const DoctorAvailabilitySlotsWidget({
    super.key,
    required this.idDoctor,
    required this.sedes,
    required this.horarios,
    this.limitePacientesDia = 15,
    this.duracionCitaMinutos = 30,
    required this.onSeleccionarCita,
  });

  @override
  State<DoctorAvailabilitySlotsWidget> createState() =>
      _DoctorAvailabilitySlotsWidgetState();
}

class _DoctorAvailabilitySlotsWidgetState
    extends State<DoctorAvailabilitySlotsWidget> {
  int _diaSeleccionadoIdx = 0;
  String? _sedeSeleccionadaId;
  TimeSlotInfo? _slotSeleccionado;
  bool _isLoading = true;
  List<Map<String, dynamic>> _citasExistentes = [];

  late final List<DateTime> _proximosDias;

  @override
  void initState() {
    super.initState();
    final hoy = DateTime.now();
    _proximosDias = List.generate(
      7,
      (i) => DateTime(hoy.year, hoy.month, hoy.day).add(Duration(days: i)),
    );

    if (widget.sedes.isNotEmpty) {
      _sedeSeleccionadaId = widget.sedes.first.id;
    }
    _cargarDisponibilidad();
  }

  Future<void> _cargarDisponibilidad() async {
    setState(() => _isLoading = true);
    try {
      final desde = _proximosDias.first;
      final hasta = _proximosDias.last.add(const Duration(days: 1));
      final citas = await AppointmentSyncService.instance
          .obtenerCitasDoctorParaRango(
        idDoctor: widget.idDoctor,
        fechaDesde: desde,
        fechaHasta: hasta,
      );
      if (mounted) {
        setState(() {
          _citasExistentes = citas;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error cargando disponibilidad en widget: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  DateTime get _diaActual => _proximosDias[_diaSeleccionadoIdx];

  DoctorSedesRow? get _sedeActual {
    if (_sedeSeleccionadaId == null && widget.sedes.isNotEmpty) {
      return widget.sedes.first;
    }
    final matches = widget.sedes.where((s) => s.id == _sedeSeleccionadaId);
    return matches.isNotEmpty ? matches.first : null;
  }

  HorariosDisponibilidadRow? get _horarioParaDiaActual {
    final diaSemana = _diaActual.weekday;
    final sedeId = _sedeActual?.id;
    final matches = widget.horarios.where((h) {
      final coincideDia = (h.diaSemana ?? 1) == diaSemana;
      final coincideSede = (sedeId == null || h.idSede == null || h.idSede == sedeId);
      return coincideDia && coincideSede;
    });
    return matches.isNotEmpty ? matches.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final locale = context.dateLocale;
    final horario = _horarioParaDiaActual;
    final esOrdenLlegada = horario?.modalidadAtencion == 'orden_llegada' ||
        _sedeActual?.modalidadAtencion == 'orden_llegada';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: theme.isDark ? 0.18 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.20 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.event_available_rounded, color: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEs ? 'Disponibilidad y Cupos en Vivo' : 'Live Availability & Slots',
                      style: GoogleFonts.mooli(fontSize: 15, fontWeight: FontWeight.bold, color: theme.primaryText),
                    ),
                    Text(
                      isEs ? 'Elige el día para ver cupos u horarios libres' : 'Pick a day to see available slots or spots',
                      style: TextStyle(fontSize: 11.5, color: theme.secondaryText),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (widget.sedes.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: widget.sedes.map((sede) {
                  final isSelected = sede.id == _sedeActual?.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        sede.nombreSede ?? (isEs ? 'Consultorio' : 'Clinic'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected ? Colors.white : theme.primaryText,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: const Color(0xFF0284C7),
                      backgroundColor: theme.surfaceTint,
                      onSelected: (_) => setState(() { _sedeSeleccionadaId = sede.id; _slotSeleccionado = null; }),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            height: 70,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _proximosDias.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final dia = _proximosDias[idx];
                final isSelected = idx == _diaSeleccionadoIdx;
                final esHoy = idx == 0;
                final esManana = idx == 1;
                final nombreDia = esHoy
                    ? (isEs ? 'HOY' : 'TODAY')
                    : (esManana ? (isEs ? 'MAÑANA' : 'TMRW') : DateFormat('EEE', locale).format(dia).toUpperCase());

                return InkWell(
                  onTap: () => setState(() { _diaSeleccionadoIdx = idx; _slotSeleccionado = null; }),
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 66,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF0284C7) : theme.surfaceTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? const Color(0xFF0284C7) : theme.borderColor,
                        width: isSelected ? 1.8 : 1.0,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(nombreDia, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : theme.secondaryText)),
                        const SizedBox(height: 2),
                        Text(dia.day.toString(), style: GoogleFonts.mooli(fontSize: 17, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : theme.primaryText)),
                        Text(DateFormat('MMM', locale).format(dia), style: TextStyle(fontSize: 10, color: isSelected ? Colors.white.withValues(alpha: 0.9) : theme.secondaryText)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: theme.borderColor),
          const SizedBox(height: 12),
          if (_isLoading)
            const SkeletonSlotsGrid(count: 8)
          else if (horario == null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.surfaceTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.borderColor),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: theme.secondaryText, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isEs
                          ? 'El especialista no tiene consultas programadas para este día.'
                          : 'The specialist has no consultations scheduled for this day.',
                      style: TextStyle(fontSize: 12.5, color: theme.secondaryText),
                    ),
                  ),
                ],
              ),
            )
          else if (esOrdenLlegada)
            _buildModalidadOrdenLlegada(theme, isEs, horario)
          else
            _buildModalidadBloquesHorarios(theme, isEs, horario),
        ],
      ),
    );
  }

  Widget _buildModalidadOrdenLlegada(FlutterFlowTheme theme, bool isEs, HorariosDisponibilidadRow horario) {
    final quota = AppointmentSyncService.instance.calcularCuposDia(
      fecha: _diaActual,
      limitePacientesDia: widget.limitePacientesDia,
      citasExistentes: _citasExistentes,
    );
    final porcentajeOcupado = (quota.citasAgendadas / quota.limiteTotal).clamp(0.0, 1.0);
    final horaInicio = horario.horaInicio?.toString() ?? '08:00';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                isEs ? 'Modalidad: Orden de Llegada' : 'Mode: Walk-in Order',
                style: GoogleFonts.mooli(fontSize: 13, fontWeight: FontWeight.bold, color: theme.primaryText),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (quota.estaAgotado ? const Color(0xFFEF4444) : const Color(0xFF16A34A))
                    .withValues(alpha: theme.isDark ? 0.22 : 0.14),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                quota.estaAgotado
                    ? (isEs ? 'Agotado' : 'Full')
                    : (isEs ? '${quota.cuposDisponibles} cupos libres' : '${quota.cuposDisponibles} spots left'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: quota.estaAgotado
                      ? (theme.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626))
                      : (theme.isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          isEs
              ? 'Atención por orden de llegada física en sala desde las $horaInicio.'
              : 'Walk-in physical arrival order starting at $horaInicio.',
          style: TextStyle(fontSize: 11.5, color: theme.secondaryText),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: porcentajeOcupado,
            minHeight: 8,
            backgroundColor: theme.borderColor,
            valueColor: AlwaysStoppedAnimation<Color>(
              quota.estaAgotado ? const Color(0xFFEF4444) : (porcentajeOcupado > 0.75 ? const Color(0xFFF59E0B) : const Color(0xFF10B981)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isEs
              ? '${quota.citasAgendadas} de ${quota.limiteTotal} cupos ocupados hoy'
              : '${quota.citasAgendadas} of ${quota.limiteTotal} spots taken today',
          style: TextStyle(fontSize: 11, color: theme.secondaryText),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: quota.estaAgotado ? theme.borderColor : const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              disabledBackgroundColor: theme.surfaceTint,
              disabledForegroundColor: theme.secondaryText,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            onPressed: quota.estaAgotado
                ? null
                : () {
                    final partes = horaInicio.split(':');
                    final h = int.tryParse(partes[0]) ?? 8;
                    final m = partes.length > 1 ? (int.tryParse(partes[1]) ?? 0) : 0;
                    final fechaHoraCita = DateTime(_diaActual.year, _diaActual.month, _diaActual.day, h, m);
                    widget.onSeleccionarCita(fechaHora: fechaHoraCita, idSede: _sedeActual?.id ?? '', modalidadAtencion: 'orden_llegada');
                  },
            icon: Icon(quota.estaAgotado ? Icons.block : Icons.bookmark_add_rounded, size: 18),
            label: Text(
              quota.estaAgotado
                  ? (isEs ? 'Cupos Agotados para este Día' : 'No Spots Left for This Day')
                  : (isEs ? 'Apartar Cupo para este Día' : 'Reserve Spot for This Day'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModalidadBloquesHorarios(FlutterFlowTheme theme, bool isEs, HorariosDisponibilidadRow horario) {
    final horaInicio = horario.horaInicio?.toString() ?? '08:00';
    final horaFin = horario.horaFin?.toString() ?? '13:00';

    final slots = AppointmentSyncService.instance.calcularBloquesHorarios(
      fecha: _diaActual,
      horaInicioStr: horaInicio,
      horaFinStr: horaFin,
      duracionBaseMinutos: widget.duracionCitaMinutos,
      citasExistentes: _citasExistentes,
    );
    final libres = slots.where((s) => !s.estaOcupado).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                isEs ? 'Modalidad: Cita con Horario Fijo' : 'Mode: Fixed-Time Appointment',
                style: GoogleFonts.mooli(fontSize: 13, fontWeight: FontWeight.bold, color: theme.primaryText),
              ),
            ),
            Text(
              isEs ? '$libres horarios libres' : '$libres slots available',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: libres > 0
                    ? (theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7))
                    : (theme.isDark ? const Color(0xFFFCA5A5) : Colors.red),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          isEs
              ? 'Duración estimada por consulta: ${widget.duracionCitaMinutos} min'
              : 'Estimated consultation duration: ${widget.duracionCitaMinutos} min',
          style: TextStyle(fontSize: 11, color: theme.secondaryText),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: slots.map((slot) {
            final isSelected = _slotSeleccionado?.horaTexto == slot.horaTexto;
            final isOccupied = slot.estaOcupado;

            Color bgColor = theme.cardSurface;
            Color borderColor = theme.borderColor;
            Color textColor = theme.primaryText;

            if (isOccupied) {
              bgColor = theme.surfaceTint;
              borderColor = theme.borderColor;
              textColor = theme.secondaryText.withValues(alpha: 0.65);
            } else if (isSelected) {
              bgColor = const Color(0xFF0284C7);
              borderColor = const Color(0xFF0284C7);
              textColor = Colors.white;
            }

            return InkWell(
              onTap: isOccupied ? null : () => setState(() => _slotSeleccionado = slot),
              borderRadius: BorderRadius.circular(8),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(8), border: Border.all(color: borderColor)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isOccupied) ...[Icon(Icons.lock_outline, size: 12, color: theme.secondaryText.withValues(alpha: 0.65)), const SizedBox(width: 4)],
                    Text(slot.horaTexto, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor, decoration: isOccupied ? TextDecoration.lineThrough : null)),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _slotSeleccionado == null ? theme.borderColor : const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              disabledBackgroundColor: theme.surfaceTint,
              disabledForegroundColor: theme.secondaryText,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            onPressed: _slotSeleccionado == null
                ? null
                : () {
                    widget.onSeleccionarCita(
                      fechaHora: _slotSeleccionado!.fechaHoraCompleta,
                      idSede: _sedeActual?.id ?? '',
                      modalidadAtencion: 'hora_fija',
                    );
                  },
            icon: const Icon(Icons.calendar_today_rounded, size: 17),
            label: Text(
              _slotSeleccionado == null
                  ? (isEs ? 'Toca un horario libre arriba' : 'Tap an available time above')
                  : (isEs ? 'Pedir Cita para las ${_slotSeleccionado!.horaTexto}' : 'Book Appointment for ${_slotSeleccionado!.horaTexto}'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
          ),
        ),
      ],
    );
  }
}
