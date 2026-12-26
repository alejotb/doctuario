import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';
import '../components/agenda_calendar_header.dart';
import '../components/agenda_timeline_list.dart';
import '../components/patient_in_box_card.dart';
import '../components/pending_labs_card.dart';
import '../dialogs/clinical_history_quick_modal.dart';
import '../../components/patient_latest_exams_quick_card.dart';
import '../../doctor_patient_detail/doctor_patient_detail_widget.dart';
import '../../../services/doctor_print_template_service.dart';

/// Disposición con selector de pestañas segmentadas para pantallas móviles.
class DoctorAgendaMobileView extends StatefulWidget {
  final String tituloMes;
  final String rangoSemanaStr;
  final DateTime inicioSemana;
  final DateTime fechaSeleccionada;
  final List<CitasRow> citasDeLaSemana;
  final List<CitasRow> citasDelDia;
  final Map<String, UsuariosRow> pacientesMap;
  final CitasRow? citaSeleccionada;
  final UsuariosRow? pacienteSeleccionado;
  final PacientesRow? pacienteDetalleSeleccionado;
  final bool cargandoHistoriaPaciente;
  final List<HistoriasClinicasRow> historiasPreviasPaciente;
  final List<ExamenesMedicosRow> examenesPendientes;
  final Map<String, UsuariosRow> pacientesExamenesMap;
  final String filtroEstado;
  final String idDoctor;
  final Set<String> diasBloqueados;

  // Callbacks
  final VoidCallback onIrAHoy;
  final ValueChanged<int> onCambiarSemana;
  final ValueChanged<DateTime> onSeleccionarDia;
  final ValueChanged<String> onFiltroChanged;
  final ValueChanged<CitasRow> onSeleccionarCita;
  final void Function(CitasRow cita, UsuariosRow? paciente) onEditarCita;
  final ValueChanged<CitasRow> onMarcarLlegada;
  final void Function(CitasRow cita, String nuevoEstado) onCambiarEstado;
  final void Function(CitasRow cita, UsuariosRow? paciente) onAbrirHistoria;
  final void Function(CitasRow cita, int minutosExtra) onExtenderDuracion;
  final VoidCallback onAbrirFichaReceta;
  final VoidCallback onVerHistoriaCompleta;
  final void Function(ExamenesMedicosRow examen, UsuariosRow? paciente)
      onRevisarExamen;
  final VoidCallback onNuevaCita;
  final VoidCallback onOrdenMedica;
  final VoidCallback onReposoMedico;
  final VoidCallback onInterconsulta;
  final VoidCallback? onInformeMedico;
  final VoidCallback? onConstanciaMedica;
  final DoctorSedesRow? sedeActual;
  final int? limitePacientesDia;
  final void Function(DateTime fecha, String hora) onAgendarEnHorario;
  final VoidCallback? onVitalsActualizados;
  final VoidCallback? onDiasBloqueadosActualizados;
  final ValueChanged<String>? onConsultaFinalizadaConAvance;
  final bool modoSeleccionTurno;
  final VoidCallback? onCancelarModoTurno;
  final VoidCallback? onActivarModoTurno;

  const DoctorAgendaMobileView({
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
  State<DoctorAgendaMobileView> createState() => _DoctorAgendaMobileViewState();
}

class _DoctorAgendaMobileViewState extends State<DoctorAgendaMobileView> {
  int _activeTab = 0; // 0: Agenda, 1: Paciente, 2: Exámenes

  @override
  void didUpdateWidget(DoctorAgendaMobileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.modoSeleccionTurno && !oldWidget.modoSeleccionTurno) {
      _activeTab = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: theme.surfaceVariant,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.borderColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildTabButton(
                  theme: theme,
                  index: 0,
                  icon: Icons.calendar_today_rounded,
                  label: '${isEs ? "Agenda" : "Schedule"} (${widget.citasDelDia.length})',
                ),
              ),
              Expanded(
                child: _buildTabButton(
                  theme: theme,
                  index: 1,
                  icon: Icons.person_outline_rounded,
                  label: isEs ? 'Paciente' : 'Patient',
                ),
              ),
              Expanded(
                child: _buildTabButton(
                  theme: theme,
                  index: 2,
                  icon: Icons.biotech_rounded,
                  label: '${isEs ? "Exámenes" : "Labs"} (${widget.examenesPendientes.length})',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_activeTab == 0) ...[
          AgendaCalendarHeader(
            tituloMes: widget.tituloMes,
            rangoSemanaStr: widget.rangoSemanaStr,
            inicioSemana: widget.inicioSemana,
            fechaSeleccionada: widget.fechaSeleccionada,
            citasDeLaSemana: widget.citasDeLaSemana,
            diasBloqueados: widget.diasBloqueados,
            idDoctor: widget.idDoctor,
            onIrAHoy: widget.onIrAHoy,
            onCambiarSemana: widget.onCambiarSemana,
            onSeleccionarDia: widget.onSeleccionarDia,
            onDiasBloqueadosActualizados: widget.onDiasBloqueadosActualizados,
          ),
          const SizedBox(height: 14),
          AgendaTimelineList(
            citasDelDia: widget.citasDelDia,
            pacientesMap: widget.pacientesMap,
            citaSeleccionada: widget.citaSeleccionada,
            filtroEstado: widget.filtroEstado,
            fechaSeleccionada: widget.fechaSeleccionada,
            sedeActual: widget.sedeActual,
            limitePacientesDia: widget.limitePacientesDia,
            modoSeleccionTurno: widget.modoSeleccionTurno,
            onCancelarModoTurno: widget.onCancelarModoTurno,
            onActivarModoTurno: widget.onActivarModoTurno,
            onNuevaCita: widget.onNuevaCita,
            onFiltroChanged: widget.onFiltroChanged,
            onSeleccionarCita: (cita) {
              widget.onSeleccionarCita(cita);
              _mostrarFichaPacienteBottomSheet(context, cita);
            },
            onEditarCita: widget.onEditarCita,
            onMarcarLlegada: widget.onMarcarLlegada,
            onCambiarEstado: widget.onCambiarEstado,
            onAbrirHistoria: widget.onAbrirHistoria,
            onExtenderDuracion: widget.onExtenderDuracion,
            onAgendarEnHorario: widget.onAgendarEnHorario,
          ),
        ] else if (_activeTab == 1) ...[
          PatientInBoxCard(
            citaSeleccionada: widget.citaSeleccionada ??
                (widget.citasDelDia.isNotEmpty ? widget.citasDelDia.first : null),
            pacienteSeleccionado: widget.pacienteSeleccionado ??
                (widget.citasDelDia.isNotEmpty
                    ? widget.pacientesMap[widget.citasDelDia.first.idPaciente]
                    : null),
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
            onConsultaFinalizadaConAvance: widget.onConsultaFinalizadaConAvance,
          ),
          if (widget.pacienteSeleccionado != null) ...[
            const SizedBox(height: 12),
            PatientLatestExamsQuickCard(
              idPaciente: widget.pacienteSeleccionado!.id,
              paciente: widget.pacienteSeleccionado,
              idDoctor: widget.idDoctor,
              onVerTodosEstudios: widget.onVerHistoriaCompleta,
            ),
          ],
        ] else ...[
          PendingLabsCard(
            examenesPendientes: widget.examenesPendientes,
            pacientesExamenesMap: widget.pacientesExamenesMap,
            onRevisarExamen: widget.onRevisarExamen,
          ),
        ],
      ],
    );
  }

  void _mostrarFichaPacienteBottomSheet(BuildContext context, CitasRow cita) {
    final parentCtx = context;
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final paciente = widget.pacientesMap[cita.idPaciente];

    void abrirDocDirecto(String tipo) {
      if (!parentCtx.mounted) return;
      ClinicalHistoryQuickModal.show(
        parentCtx,
        idDoctor: widget.idDoctor,
        cita: cita,
        paciente: paciente,
        tipoDocumentoInicial: tipo,
        onConsultaFinalizada: () => widget.onVitalsActualizados?.call(),
      );
    }

    void abrirExpedienteDirecto() {
      if (!parentCtx.mounted || cita.idPaciente == null) return;
      Navigator.push(
        parentCtx,
        MaterialPageRoute(
          builder: (_) => DoctorPatientDetailWidget(
            idDoctor: widget.idDoctor,
            idPaciente: cita.idPaciente!,
          ),
        ),
      ).then((_) => widget.onVitalsActualizados?.call());
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => Container(
          decoration: BoxDecoration(
            color: theme.cardSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: theme.borderColor)),
          ),
          child: ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.outlineStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: theme.primaryContainer,
                    backgroundImage: paciente?.fotoUrl != null &&
                            paciente!.fotoUrl!.isNotEmpty
                        ? NetworkImage(paciente.fotoUrl!)
                        : null,
                    child: paciente?.fotoUrl == null || paciente!.fotoUrl!.isEmpty
                        ? Text(
                            paciente?.nombre?.isNotEmpty == true
                                ? paciente!.nombre![0].toUpperCase()
                                : 'P',
                            style: theme.titleMd
                                .copyWith(color: theme.onPrimaryContainer),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          paciente?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
                          style: theme.titleMd,
                        ),
                        Text(
                          '${isEs ? "C.I." : "ID"}: ${paciente?.cedula ?? "N/D"} · ${paciente?.telefono ?? "N/D"}',
                          style: theme.bodySm.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${isEs ? "Cita" : "Appt"}: ${cita.fechaHora != null ? DateFormat('hh:mm a').format(cita.fechaHora!.toLocal()) : (isEs ? "Hora" : "Time")} · ${(cita.estado ?? (isEs ? "Programada" : "Scheduled")).toUpperCase()}',
                            style: theme.labelSm.copyWith(
                              fontSize: 10,
                              color: theme.onPrimaryContainer,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: Icon(Icons.close_rounded,
                        size: 20, color: theme.secondaryText),
                  ),
                ],
              ),
              if (paciente?.telefono != null &&
                  paciente!.telefono!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: Icon(Icons.phone_outlined,
                            color: theme.primary, size: 16),
                        label: Text(
                          isEs ? 'Llamar' : 'Call',
                          style: theme.labelMd.copyWith(color: theme.primary),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: theme.borderColor),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () =>
                            launchUrl(Uri.parse('tel:${paciente.telefono}')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: Icon(Icons.chat_bubble_outline_rounded,
                            color: theme.success, size: 16),
                        label: Text(
                          'WhatsApp',
                          style: theme.labelMd.copyWith(color: theme.success),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: theme.borderColor),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          final cleanPhone = paciente.telefono!
                              .replaceAll(RegExp(r'[^0-9]'), '');
                          launchUrl(
                            Uri.parse(
                                'https://wa.me/$cleanPhone?text=Hola%20${paciente.nombre ?? "Paciente"},%20le%20escribo%20del%20consultorio%20médico.'),
                            mode: LaunchMode.externalApplication,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
              Divider(height: 24, color: theme.borderColor),
              PatientInBoxCard(
                citaSeleccionada: cita,
                pacienteSeleccionado: paciente,
                pacienteDetalleSeleccionado:
                    widget.citaSeleccionada?.id == cita.id
                        ? widget.pacienteDetalleSeleccionado
                        : null,
                cargandoHistoriaPaciente:
                    widget.citaSeleccionada?.id == cita.id
                        ? widget.cargandoHistoriaPaciente
                        : false,
                historiasPreviasPaciente:
                    widget.citaSeleccionada?.id == cita.id
                        ? widget.historiasPreviasPaciente
                        : const [],
                idDoctor: widget.idDoctor,
                onAbrirFichaReceta: () {
                  Navigator.pop(ctx);
                  abrirDocDirecto(DoctorDocumentTypes.receta);
                },
                onVerHistoriaCompleta: () {
                  Navigator.pop(ctx);
                  abrirExpedienteDirecto();
                },
                onOrdenMedica: () {
                  Navigator.pop(ctx);
                  abrirDocDirecto(DoctorDocumentTypes.orden);
                },
                onReposoMedico: () {
                  Navigator.pop(ctx);
                  abrirDocDirecto(DoctorDocumentTypes.reposo);
                },
                onInterconsulta: () {
                  Navigator.pop(ctx);
                  abrirDocDirecto(DoctorDocumentTypes.interconsulta);
                },
                onInformeMedico: () {
                  Navigator.pop(ctx);
                  abrirDocDirecto(DoctorDocumentTypes.informe);
                },
                onConstanciaMedica: () {
                  Navigator.pop(ctx);
                  abrirDocDirecto(DoctorDocumentTypes.constancia);
                },
                onMarcarLlegada: (c) {
                  Navigator.pop(ctx);
                  widget.onMarcarLlegada(c);
                },
                onVitalsActualizados: widget.onVitalsActualizados,
                onConsultaFinalizadaConAvance: (citaId) {
                  if (ctx.mounted) Navigator.pop(ctx);
                  widget.onConsultaFinalizadaConAvance?.call(citaId);
                },
              ),
              if (paciente != null) ...[
                const SizedBox(height: 12),
                PatientLatestExamsQuickCard(
                  idPaciente: paciente.id,
                  paciente: paciente,
                  idDoctor: widget.idDoctor,
                  onVerTodosEstudios: () {
                    Navigator.pop(ctx);
                    abrirExpedienteDirecto();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required FlutterFlowTheme theme,
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _activeTab == index;
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? theme.cardSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? theme.primary : theme.secondaryText,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.labelMd.copyWith(
                  color: isSelected ? theme.primaryText : theme.secondaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
