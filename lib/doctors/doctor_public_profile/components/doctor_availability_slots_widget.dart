import 'package:flutter/material.dart';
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
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: theme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.event_available_rounded, color: theme.onPrimaryContainer, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEs ? 'Disponibilidad y Cupos en Vivo' : 'Live Availability & Slots',
                      style: theme.titleMd,
                    ),
                    Text(
                      isEs ? 'Elige el día para ver cupos u horarios libres' : 'Pick a day to see available slots or spots',
                      style: theme.bodySm,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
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
                        style: theme.labelMd.copyWith(
                          color: isSelected ? theme.onPrimary : theme.primaryText,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: theme.primary,
                      backgroundColor: theme.surfaceVariant,
                      side: BorderSide(color: isSelected ? theme.primary : theme.borderColor),
                      onSelected: (_) => setState(() {
                        _sedeSeleccionadaId = sede.id;
                        _slotSeleccionado = null;
                      }),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 74,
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
                  onTap: () => setState(() {
                    _diaSeleccionadoIdx = idx;
                    _slotSeleccionado = null;
                  }),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 68,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? theme.primary : theme.primaryBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? theme.primary : theme.borderColor,
                        width: 1.0,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          nombreDia,
                          style: theme.labelSm.copyWith(
                            fontSize: 10,
                            color: isSelected ? theme.onPrimary : theme.secondaryText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dia.day.toString(),
                          style: theme.metricLg.copyWith(
                            fontSize: 18,
                            color: isSelected ? theme.onPrimary : theme.primaryText,
                          ),
                        ),
                        Text(
                          DateFormat('MMM', locale).format(dia),
                          style: theme.labelSm.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: isSelected ? theme.onPrimary.withValues(alpha: 0.9) : theme.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: theme.borderColor),
          const SizedBox(height: 14),
          if (_isLoading)
            const SkeletonSlotsGrid(count: 8)
          else if (horario == null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.primaryBackground,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.borderColor),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: theme.secondaryText, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isEs
                          ? 'El especialista no tiene consultas programadas para este día.'
                          : 'The specialist has no consultations scheduled for this day.',
                      style: theme.bodySm,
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
                style: theme.labelLg,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: quota.estaAgotado ? theme.errorContainer : theme.successContainer,
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Text(
                quota.estaAgotado
                    ? (isEs ? 'Agotado' : 'Full')
                    : (isEs ? '${quota.cuposDisponibles} cupos libres' : '${quota.cuposDisponibles} spots left'),
                style: theme.labelSm.copyWith(
                  color: quota.estaAgotado ? theme.onErrorContainer : theme.onSuccessContainer,
                  fontFeatures: const [FontFeature.tabularFigures()],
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
          style: theme.bodySm,
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: porcentajeOcupado,
            minHeight: 8,
            backgroundColor: theme.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(
              quota.estaAgotado
                  ? theme.error
                  : (porcentajeOcupado > 0.75 ? theme.warning : theme.success),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isEs
              ? '${quota.citasAgendadas} de ${quota.limiteTotal} cupos ocupados hoy'
              : '${quota.citasAgendadas} of ${quota.limiteTotal} spots taken today',
          style: theme.bodySm.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: quota.estaAgotado ? theme.surfaceVariant : theme.primary,
              foregroundColor: quota.estaAgotado ? theme.secondaryText : theme.onPrimary,
              disabledBackgroundColor: theme.surfaceVariant,
              disabledForegroundColor: theme.secondaryText,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              elevation: 0,
            ),
            onPressed: quota.estaAgotado
                ? null
                : () {
                    final partes = horaInicio.split(':');
                    final h = int.tryParse(partes[0]) ?? 8;
                    final m = partes.length > 1 ? (int.tryParse(partes[1]) ?? 0) : 0;
                    final fechaHoraCita = DateTime(_diaActual.year, _diaActual.month, _diaActual.day, h, m);
                    widget.onSeleccionarCita(
                      fechaHora: fechaHoraCita,
                      idSede: _sedeActual?.id ?? '',
                      modalidadAtencion: 'orden_llegada',
                    );
                  },
            icon: Icon(quota.estaAgotado ? Icons.block : Icons.bookmark_add_outlined, size: 18),
            label: Text(
              quota.estaAgotado
                  ? (isEs ? 'Cupos Agotados para este Día' : 'No Spots Left for This Day')
                  : (isEs ? 'Apartar Cupo para este Día' : 'Reserve Spot for This Day'),
              style: theme.labelLg.copyWith(
                color: quota.estaAgotado ? theme.secondaryText : theme.onPrimary,
              ),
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
                style: theme.labelLg,
              ),
            ),
            Text(
              isEs ? '$libres horarios libres' : '$libres slots available',
              style: theme.labelMd.copyWith(
                color: libres > 0 ? theme.primary : theme.error,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          isEs
              ? 'Duración estimada por consulta: ${widget.duracionCitaMinutos} min'
              : 'Estimated consultation duration: ${widget.duracionCitaMinutos} min',
          style: theme.bodySm,
        ),
        const SizedBox(height: 14),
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
              bgColor = theme.surfaceVariant;
              borderColor = theme.borderColor;
              textColor = theme.secondaryText.withValues(alpha: 0.65);
            } else if (isSelected) {
              bgColor = theme.primary;
              borderColor = theme.primary;
              textColor = theme.onPrimary;
            }

            return InkWell(
              onTap: isOccupied ? null : () => setState(() => _slotSeleccionado = slot),
              borderRadius: BorderRadius.circular(8),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isOccupied) ...[
                      Icon(Icons.lock_outline, size: 12, color: theme.secondaryText.withValues(alpha: 0.65)),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      slot.horaTexto,
                      style: theme.labelMd.copyWith(
                        color: textColor,
                        decoration: isOccupied ? TextDecoration.lineThrough : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _slotSeleccionado == null ? theme.surfaceVariant : theme.primary,
              foregroundColor: _slotSeleccionado == null ? theme.secondaryText : theme.onPrimary,
              disabledBackgroundColor: theme.surfaceVariant,
              disabledForegroundColor: theme.secondaryText,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
            icon: const Icon(Icons.calendar_today_outlined, size: 17),
            label: Text(
              _slotSeleccionado == null
                  ? (isEs ? 'Toca un horario libre arriba' : 'Tap an available time above')
                  : (isEs
                      ? 'Agendar cita · ${_slotSeleccionado!.horaTexto}'
                      : 'Book Appointment · ${_slotSeleccionado!.horaTexto}'),
              style: theme.labelLg.copyWith(
                color: _slotSeleccionado == null ? theme.secondaryText : theme.onPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
