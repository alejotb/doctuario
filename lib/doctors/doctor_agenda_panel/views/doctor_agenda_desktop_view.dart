import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/citas_service.dart';
import '../../../services/doctor_agenda_session_service.dart';
import '../../../services/doctor_vacation_service.dart';
import '../../../services/i18n_service.dart';
import '../../../services/queue_schedule_service.dart';
import '../components/patient_in_box_card.dart';
import '../components/pending_labs_card.dart';
import '../../components/patient_latest_exams_quick_card.dart';

/// Disposición de dos columnas para pantallas de escritorio/laptop.
/// Combina en un único contenedor la cabecera de Agenda Médica, la fila de los 7 días,
/// la vista de Lista (con orden de llegada dinámico y botón "+ Nueva cita") y la rejilla semanal.
class DoctorAgendaDesktopView extends StatefulWidget {
  final String tituloMes, rangoSemanaStr, filtroEstado, idDoctor;
  final DateTime inicioSemana, fechaSeleccionada;
  final DoctorSedesRow? sedeActual;
  final int? limitePacientesDia;
  final List<CitasRow> citasDeLaSemana, citasDelDia;
  final Map<String, UsuariosRow> pacientesMap, pacientesExamenesMap;
  final CitasRow? citaSeleccionada;
  final UsuariosRow? pacienteSeleccionado;
  final PacientesRow? pacienteDetalleSeleccionado;
  final bool cargandoHistoriaPaciente, modoSeleccionTurno;
  final List<HistoriasClinicasRow> historiasPreviasPaciente;
  final List<ExamenesMedicosRow> examenesPendientes;
  final Set<String> diasBloqueados;
  final VoidCallback onIrAHoy,
      onAbrirFichaReceta,
      onVerHistoriaCompleta,
      onNuevaCita,
      onOrdenMedica,
      onReposoMedico,
      onInterconsulta;
  final VoidCallback? onInformeMedico, onConstanciaMedica;
  final ValueChanged<int> onCambiarSemana;
  final ValueChanged<DateTime> onSeleccionarDia;
  final ValueChanged<String> onFiltroChanged;
  final ValueChanged<CitasRow> onSeleccionarCita, onMarcarLlegada;
  final void Function(CitasRow cita, UsuariosRow? paciente) onEditarCita,
      onAbrirHistoria;
  final void Function(CitasRow cita, String nuevoEstado) onCambiarEstado;
  final void Function(CitasRow cita, int minutosExtra) onExtenderDuracion;
  final void Function(ExamenesMedicosRow examen, UsuariosRow? paciente)
      onRevisarExamen;
  final void Function(DateTime fecha, String hora) onAgendarEnHorario;
  final VoidCallback? onVitalsActualizados,
      onDiasBloqueadosActualizados,
      onCancelarModoTurno,
      onActivarModoTurno;
  final ValueChanged<String>? onConsultaFinalizadaConAvance;

  const DoctorAgendaDesktopView({
    super.key,
    required this.tituloMes,
    required this.rangoSemanaStr,
    required this.inicioSemana,
    required this.fechaSeleccionada,
    this.sedeActual,
    this.limitePacientesDia,
    this.modoSeleccionTurno = false,
    this.onCancelarModoTurno,
    this.onActivarModoTurno,
    required this.citasDeLaSemana,
    required this.citasDelDia,
    required this.pacientesMap,
    required this.citaSeleccionada,
    required this.pacienteSeleccionado,
    required this.pacienteDetalleSeleccionado,
    required this.cargandoHistoriaPaciente,
    required this.historiasPreviasPaciente,
    required this.examenesPendientes,
    required this.pacientesExamenesMap,
    required this.filtroEstado,
    required this.idDoctor,
    this.diasBloqueados = const {},
    required this.onIrAHoy,
    required this.onCambiarSemana,
    required this.onSeleccionarDia,
    required this.onFiltroChanged,
    required this.onSeleccionarCita,
    required this.onEditarCita,
    required this.onMarcarLlegada,
    required this.onCambiarEstado,
    required this.onAbrirHistoria,
    required this.onExtenderDuracion,
    required this.onAbrirFichaReceta,
    required this.onVerHistoriaCompleta,
    required this.onRevisarExamen,
    required this.onNuevaCita,
    required this.onOrdenMedica,
    required this.onReposoMedico,
    required this.onInterconsulta,
    this.onInformeMedico,
    this.onConstanciaMedica,
    required this.onAgendarEnHorario,
    this.onVitalsActualizados,
    this.onDiasBloqueadosActualizados,
    this.onConsultaFinalizadaConAvance,
  });

  @override
  State<DoctorAgendaDesktopView> createState() =>
      _DoctorAgendaDesktopViewState();
}

class _DoctorAgendaDesktopViewState extends State<DoctorAgendaDesktopView> {
  late bool _verListaCitados;

  @override
  void initState() {
    super.initState();
    _verListaCitados = DoctorAgendaSessionService.instance
        .getCachedPreferListView(widget.idDoctor);
  }

  void _toggleModoLista(bool isList) {
    setState(() => _verListaCitados = isList);
    DoctorAgendaSessionService.instance
        .savePreferListView(widget.idDoctor, isList);
  }

  String _formatRange(CitasRow c) {
    final start = c.fechaHoraEstimadaActual ?? c.fechaHora;
    if (start == null) return '--:--';
    final localStart = start.toLocal();
    final dur = c.duracionMinutos ?? 30;
    final localEnd = localStart.add(Duration(minutes: dur));
    String fmt(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return '${fmt(localStart)} – ${fmt(localEnd)}';
  }

  Widget _buildListaCitadosDelDia(BuildContext context, bool isEs) {
    final theme = FlutterFlowTheme.of(context);
    final citas =
        QueueScheduleService.ordenarCitasPorLlegadaYTurno(widget.citasDelDia);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: theme.surfaceVariant.withValues(alpha: 0.6),
            border: Border(bottom: BorderSide(color: theme.borderColor)),
          ),
          child: Row(
            children: [
              Icon(Icons.sort_rounded, size: 16, color: theme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isEs
                      ? 'Orden dinámico: En consulta → Orden de llegada → Citados'
                      : 'Dynamic queue: Active → Arrival order → Scheduled',
                  style: theme.bodySm,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: widget.onNuevaCita,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  foregroundColor: theme.onPrimary,
                  elevation: 0,
                  visualDensity: VisualDensity.compact,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.add_rounded, size: 15),
                label: Text(
                  isEs ? '+ Nueva cita' : '+ New appt',
                  style: theme.labelSm.copyWith(color: theme.onPrimary),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: citas.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.people_outline_rounded,
                            size: 42,
                            color: theme.secondaryText.withValues(alpha: 0.6)),
                        const SizedBox(height: 8),
                        Text(
                          isEs
                              ? 'No hay pacientes citados para este día.'
                              : 'No patients scheduled for this day.',
                          style:
                              theme.bodyMd.copyWith(color: theme.secondaryText),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: widget.onNuevaCita,
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label:
                              Text(isEs ? 'Agregar cita' : 'Add appointment'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: citas.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final c = citas[idx];
                    final pac = widget.pacientesMap[c.idPaciente];
                    final isSelected = widget.citaSeleccionada?.id == c.id;
                    final dur = c.duracionMinutos ?? 30;
                    final estado = CitaEstadoHelper.normalizar(c.estado);
                    final isPending =
                        estado == 'por_confirmar' || estado == 'solicitada';
                    final isFinalizada = CitaEstadoHelper.esFinalizada(estado);
                    final isAusente = CitaEstadoHelper.esAusente(estado);
                    final isEnConsulta = estado == 'en_consulta';
                    final llego =
                        (c.llegadaConfirmada == true) || estado == 'en_espera';
                    final ordenLleg = c.ordenLlegada ?? c.posicionCola;
                    final horaLlegadaLocal = c.horaLlegada?.toLocal();

                    Color badgeBg = theme.successContainer;
                    Color badgeFg = theme.onSuccessContainer;
                    String badgeLabel = isEs ? 'Confirmada' : 'Confirmed';

                    if (isEnConsulta) {
                      badgeBg = theme.primaryContainer;
                      badgeFg = theme.onPrimaryContainer;
                      badgeLabel = isEs ? 'En consulta' : 'In visit';
                    } else if (isFinalizada) {
                      badgeBg = theme.surfaceVariant;
                      badgeFg = theme.secondaryText;
                      badgeLabel = isEs ? 'Completada' : 'Completed';
                    } else if (isAusente) {
                      badgeBg = theme.errorContainer;
                      badgeFg = theme.onErrorContainer;
                      badgeLabel = isEs ? 'Ausente' : 'No-show';
                    } else if (isPending) {
                      badgeBg = theme.warningContainer;
                      badgeFg = theme.onWarningContainer;
                      badgeLabel = isEs ? 'Por confirmar' : 'Pending';
                    } else if (llego) {
                      badgeBg = theme.secondaryContainer;
                      badgeFg = theme.onSecondaryContainer;
                      badgeLabel = horaLlegadaLocal != null
                          ? '${isEs ? "Llegó" : "Arrived"} ${ordenLleg != null ? "#$ordenLleg · " : ""}${DateFormat('HH:mm').format(horaLlegadaLocal)}'
                          : (isEs
                              ? 'En sala${ordenLleg != null ? " #$ordenLleg" : ""}'
                              : 'Waiting${ordenLleg != null ? " #$ordenLleg" : ""}');
                    }

                    return InkWell(
                      onTap: () => widget.onSeleccionarCita(c),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? theme.primaryContainer
                                  .withValues(alpha: theme.isDark ? 0.35 : 0.45)
                              : isPending
                                  ? theme.warningContainer.withValues(
                                      alpha: theme.isDark ? 0.35 : 0.55)
                                  : theme.surfaceVariant,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? theme.primary
                                : isPending
                                    ? theme.warning
                                    : (llego && !isFinalizada
                                        ? theme.secondary
                                        : theme.borderColor),
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: llego && !isFinalizada
                                    ? theme.secondaryContainer
                                    : theme.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                llego && ordenLleg != null
                                    ? 'L#$ordenLleg'
                                    : '#${c.turnoNumero ?? (idx + 1)}',
                                style: theme.labelSm.copyWith(
                                  color: llego && !isFinalizada
                                      ? theme.onSecondaryContainer
                                      : theme.onPrimaryContainer,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pac?.nombre ??
                                        (isEs ? 'Paciente' : 'Patient'),
                                    style: theme.labelLg,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${_formatRange(c)} · $dur min · ${c.motivo ?? (isEs ? 'Consulta' : 'Visit')}',
                                    style: theme.bodySm.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (!llego &&
                                !isEnConsulta &&
                                !isFinalizada &&
                                !isAusente &&
                                !isPending) ...[
                              OutlinedButton.icon(
                                onPressed: () => widget.onMarcarLlegada(c),
                                icon: const Icon(Icons.how_to_reg_rounded,
                                    size: 14),
                                label: Text(
                                  isEs ? 'Llegó' : 'Arrived',
                                  style: theme.labelSm
                                      .copyWith(color: theme.secondary),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: theme.secondary,
                                  side: BorderSide(
                                      color: theme.secondary
                                          .withValues(alpha: 0.5)),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  minimumSize: const Size(0, 28),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                badgeLabel,
                                style: theme.labelSm.copyWith(
                                  fontSize: 10.5,
                                  color: badgeFg,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildUnifiedScheduleGrid(BuildContext context, bool isEs) {
    final theme = FlutterFlowTheme.of(context);
    const diasEs = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    const diasEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Container(
      height: 650,
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: theme.cardSurface,
                border: Border(bottom: BorderSide(color: theme.borderColor)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _verListaCitados
                              ? (isEs ? 'Lista de citados' : 'Daily queue')
                              : (isEs ? 'Agenda semanal' : 'Weekly schedule'),
                          style: theme.titleMd,
                        ),
                        Text(
                          '${widget.rangoSemanaStr} · ${widget.tituloMes}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.bodySm.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: theme.surfaceVariant,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: theme.borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildSegBtn(
                              theme: theme,
                              label: isEs ? 'Semanal' : 'Week',
                              selected: !_verListaCitados,
                              onTap: () => _toggleModoLista(false),
                            ),
                            _buildSegBtn(
                              theme: theme,
                              label: isEs
                                  ? 'Lista (${widget.citasDelDia.length})'
                                  : 'List (${widget.citasDelDia.length})',
                              selected: _verListaCitados,
                              onTap: () => _toggleModoLista(true),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          minimumSize: const Size(44, 34),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          side: BorderSide(color: theme.borderColor),
                        ),
                        onPressed: widget.onIrAHoy,
                        child: Text(isEs ? 'Hoy' : 'Today',
                            style:
                                theme.labelMd.copyWith(color: theme.primary)),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: Icon(Icons.chevron_left_rounded,
                            size: 20, color: theme.primaryText),
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => widget.onCambiarSemana(-1),
                      ),
                      IconButton(
                        icon: Icon(Icons.chevron_right_rounded,
                            size: 20, color: theme.primaryText),
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => widget.onCambiarSemana(1),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Fila de los 7 días
            Container(
              decoration: BoxDecoration(
                color: theme.surfaceVariant,
                border: Border(bottom: BorderSide(color: theme.borderColor)),
              ),
              child: Row(
                children: List.generate(7, (i) {
                  final dia = widget.inicioSemana.add(Duration(days: i));
                  final esHoy = DateUtils.isSameDay(dia, DateTime.now());
                  final esSel =
                      DateUtils.isSameDay(dia, widget.fechaSeleccionada);
                  final esBloq = DoctorVacationService.estaBloqueado(
                      dia, widget.diasBloqueados);
                  final count = widget.citasDeLaSemana
                      .where((c) =>
                          c.fechaHora != null &&
                          DateUtils.isSameDay(c.fechaHora!.toLocal(), dia))
                      .length;
                  final nomDia = isEs ? diasEs[i] : diasEn[i];

                  return Expanded(
                    child: InkWell(
                      onTap: esBloq ? null : () => widget.onSeleccionarDia(dia),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 6),
                        decoration: BoxDecoration(
                          color: esBloq
                              ? theme.borderColor.withValues(alpha: 0.45)
                              : (esSel
                                  ? theme.primary
                                  : (esHoy
                                      ? theme.primaryContainer
                                      : Colors.transparent)),
                          border: Border(
                              right: i < 6
                                  ? BorderSide(color: theme.borderColor)
                                  : BorderSide.none),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              nomDia.toUpperCase(),
                              style: theme.labelSm.copyWith(
                                fontSize: 10,
                                color: esSel
                                    ? theme.onPrimary.withValues(alpha: 0.9)
                                    : (esHoy
                                        ? theme.onPrimaryContainer
                                        : theme.secondaryText),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${dia.day}',
                                  style: theme.titleMd.copyWith(
                                    color: esSel
                                        ? theme.onPrimary
                                        : (esHoy
                                            ? theme.onPrimaryContainer
                                            : theme.primaryText),
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                if (count > 0) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: esSel
                                          ? theme.onPrimary
                                              .withValues(alpha: 0.22)
                                          : theme.primary,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '$count',
                                      style: theme.labelSm.copyWith(
                                        fontSize: 9.5,
                                        color: theme.onPrimary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            // Cuerpo: Lista de citados o Rejilla semanal
            Expanded(
              child: _verListaCitados
                  ? _buildListaCitadosDelDia(context, isEs)
                  : CustomPaint(
                      painter: _DoctorGridPainter(
                        lineColor: theme.borderColor
                            .withValues(alpha: theme.isDark ? 0.45 : 0.65),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: List.generate(7, (index) {
                          final dia =
                              widget.inicioSemana.add(Duration(days: index));
                          final citasDia =
                              QueueScheduleService.ordenarCitasPorLlegadaYTurno(
                            widget.citasDeLaSemana.where((c) {
                              final f = c.fechaHora?.toLocal();
                              return f != null &&
                                  DateUtils.isSameDay(f, dia);
                            }).toList(),
                          );

                          final esSeleccionado = DateUtils.isSameDay(
                              dia, widget.fechaSeleccionada);

                          return Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: esSeleccionado
                                    ? theme.primaryContainer.withValues(
                                        alpha: theme.isDark ? 0.16 : 0.25)
                                    : Colors.transparent,
                                border: Border(
                                    right: index < 6
                                        ? BorderSide(color: theme.borderColor)
                                        : BorderSide.none),
                              ),
                              child: citasDia.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.all(6.0),
                                      child: Align(
                                        alignment: Alignment.topCenter,
                                        child: SizedBox(
                                          width: double.infinity,
                                          child: OutlinedButton(
                                            onPressed: () =>
                                                widget.onAgendarEnHorario(
                                                    dia, '08:00 AM'),
                                            style: OutlinedButton.styleFrom(
                                              backgroundColor:
                                                  theme.cardSurface,
                                              foregroundColor: theme.primary,
                                              side: BorderSide(
                                                  color: theme.borderColor),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 10),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8)),
                                            ),
                                            child: Text(
                                              isEs ? '+ Agendar' : '+ Book',
                                              textAlign: TextAlign.center,
                                              style: theme.labelSm
                                                  .copyWith(color: theme.primary),
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                  : ListView(
                                      padding: const EdgeInsets.all(6),
                                      children: [
                                        ...citasDia.map((c) => _buildCitaCard(
                                              theme,
                                              c,
                                              widget.pacientesMap[c.idPaciente],
                                              dia,
                                              widget.citaSeleccionada?.id ==
                                                  c.id,
                                              isEs,
                                            )),
                                        const SizedBox(height: 4),
                                        SizedBox(
                                          width: double.infinity,
                                          child: OutlinedButton(
                                            onPressed: () =>
                                                widget.onAgendarEnHorario(
                                                    dia, '08:00 AM'),
                                            style: OutlinedButton.styleFrom(
                                              backgroundColor:
                                                  theme.surfaceVariant,
                                              foregroundColor:
                                                  theme.primaryText,
                                              side: BorderSide(
                                                  color: theme.borderColor),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 8),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8)),
                                            ),
                                            child: Text(
                                              isEs
                                                  ? '+ Nueva cita'
                                                  : '+ New appt',
                                              textAlign: TextAlign.center,
                                              style: theme.labelSm.copyWith(
                                                  color: theme.primaryText),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          );
                        }),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegBtn({
    required FlutterFlowTheme theme,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? theme.cardSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: theme.labelMd.copyWith(
            color: selected ? theme.primaryText : theme.secondaryText,
          ),
        ),
      ),
    );
  }

  Widget _buildCitaCard(FlutterFlowTheme theme, CitasRow c, UsuariosRow? pac,
      DateTime dia, bool isSelected, bool isEs) {
    final horaStr = _formatRange(c);
    final estado = CitaEstadoHelper.normalizar(c.estado);
    final esSobrecitaPorConfirmar =
        estado == 'solicitada' || estado == 'por_confirmar';
    final esAusente = CitaEstadoHelper.esAusente(estado);

    Color estadoColor = theme.outlineStrong;
    if (esSobrecitaPorConfirmar) {
      estadoColor = theme.warning;
    } else if (estado == 'en_espera' || (c.llegadaConfirmada ?? false)) {
      estadoColor = theme.secondary;
    } else if (estado == 'en_consulta') {
      estadoColor = theme.primary;
    } else if (CitaEstadoHelper.esFinalizada(estado)) {
      estadoColor = theme.success;
    } else if (esAusente || estado == 'cancelada') {
      estadoColor = theme.error;
    }

    return InkWell(
      onTap: () {
        widget.onSeleccionarCita(c);
        if (!DateUtils.isSameDay(dia, widget.fechaSeleccionada)) {
          widget.onSeleccionarDia(dia);
        }
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.primaryContainer
                  .withValues(alpha: theme.isDark ? 0.45 : 0.65)
              : (esSobrecitaPorConfirmar
                  ? theme.warningContainer
                  : theme.cardSurface),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? theme.primary
                : (esSobrecitaPorConfirmar
                    ? theme.warning
                    : (estado == 'en_consulta'
                        ? theme.primary
                        : (estado == 'en_espera'
                            ? theme.secondary
                            : theme.borderColor))),
            width: isSelected ? 1.6 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    horaStr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.labelSm.copyWith(
                      fontSize: 10,
                      color: theme.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (c.llegadaConfirmada == true)
                      Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: Icon(Icons.check_circle_rounded,
                            size: 11, color: theme.success),
                      ),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle, color: estadoColor),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              pac?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.labelMd,
            ),
            if (c.motivo != null && c.motivo!.isNotEmpty) ...[
              const SizedBox(height: 1),
              Text(
                c.motivo!.replaceFirst('[SOBRECITA] ', ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.bodySm.copyWith(fontSize: 10.5),
              ),
            ],
            if (esSobrecitaPorConfirmar) ...[
              const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.cardSurface.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        isEs ? 'Confirmar' : 'Confirm',
                        overflow: TextOverflow.ellipsis,
                        style: theme.labelSm.copyWith(
                          fontSize: 9.5,
                          color: theme.onWarningContainer,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => widget.onCambiarEstado(c, 'confirmada'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Icon(Icons.check_circle_rounded,
                                size: 15, color: theme.success),
                          ),
                        ),
                        InkWell(
                          onTap: () => widget.onCambiarEstado(c, 'cancelada'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Icon(Icons.cancel_rounded,
                                size: 15, color: theme.error),
                          ),
                        ),
                      ],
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

  @override
  Widget build(BuildContext context) {
    final isEs = context.isEs;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 7, child: _buildUnifiedScheduleGrid(context, isEs)),
        const SizedBox(width: 20),
        Expanded(
          flex: 5,
          child: Column(
            children: [
              PatientInBoxCard(
                citaSeleccionada: widget.citaSeleccionada,
                pacienteSeleccionado: widget.pacienteSeleccionado,
                pacienteDetalleSeleccionado: widget.pacienteDetalleSeleccionado,
                cargandoHistoriaPaciente: widget.cargandoHistoriaPaciente,
                historiasPreviasPaciente: widget.historiasPreviasPaciente,
                idDoctor: widget.idDoctor,
                onAbrirFichaReceta: widget.onAbrirFichaReceta,
                onVerHistoriaCompleta: widget.onVerHistoriaCompleta,
                onOrdenMedica: widget.onOrdenMedica,
                onReposoMedico: widget.onReposoMedico,
                onInterconsulta: widget.onInterconsulta,
                onInformeMedico: widget.onInformeMedico,
                onConstanciaMedica: widget.onConstanciaMedica,
                onMarcarLlegada: widget.onMarcarLlegada,
                onVitalsActualizados: widget.onVitalsActualizados,
                onConsultaFinalizadaConAvance:
                    widget.onConsultaFinalizadaConAvance,
              ),
              if (widget.pacienteSeleccionado != null) ...[
                const SizedBox(height: 16),
                PatientLatestExamsQuickCard(
                  idPaciente: widget.pacienteSeleccionado!.id,
                  paciente: widget.pacienteSeleccionado,
                  idDoctor: widget.idDoctor,
                  onVerTodosEstudios: widget.onVerHistoriaCompleta,
                ),
              ],
              const SizedBox(height: 16),
              PendingLabsCard(
                examenesPendientes: widget.examenesPendientes,
                pacientesExamenesMap: widget.pacientesExamenesMap,
                onRevisarExamen: widget.onRevisarExamen,
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ],
    );
  }
}

class _DoctorGridPainter extends CustomPainter {
  final Color lineColor;
  const _DoctorGridPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0;
    for (double y = 48.0; y < size.height; y += 48.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DoctorGridPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}
