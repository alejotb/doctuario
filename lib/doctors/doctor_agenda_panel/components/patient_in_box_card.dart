import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/citas_service.dart';
import '../../../services/gemini_ai_service.dart';
import '../../../services/i18n_service.dart';
import '../../components/doctor_gemini_config_dialog.dart';
import '../../doctor_consultation/doctor_consultation_workspace_widget.dart';
import '../dialogs/edit_vitals_dialog.dart';
import '../dialogs/appointment_studies_procedures_modal.dart';

/// Tarjeta que muestra el paciente en consulta activa / seleccionado con signos vitales y antecedentes.
class PatientInBoxCard extends StatelessWidget {
  final CitasRow? citaSeleccionada;
  final UsuariosRow? pacienteSeleccionado;
  final PacientesRow? pacienteDetalleSeleccionado;
  final bool cargandoHistoriaPaciente;
  final List<HistoriasClinicasRow> historiasPreviasPaciente;
  final String idDoctor;
  final VoidCallback onAbrirFichaReceta;
  final VoidCallback onVerHistoriaCompleta;
  final VoidCallback? onOrdenMedica;
  final VoidCallback? onReposoMedico;
  final VoidCallback? onInterconsulta;
  final VoidCallback? onInformeMedico;
  final VoidCallback? onConstanciaMedica;
  final VoidCallback? onVitalsActualizados;
  final VoidCallback? onIniciarConsulta;
  final ValueChanged<CitasRow>? onMarcarLlegada;
  final ValueChanged<String>? onConsultaFinalizadaConAvance;

  const PatientInBoxCard({
    super.key,
    required this.citaSeleccionada,
    required this.pacienteSeleccionado,
    required this.pacienteDetalleSeleccionado,
    required this.cargandoHistoriaPaciente,
    required this.historiasPreviasPaciente,
    required this.idDoctor,
    required this.onAbrirFichaReceta,
    required this.onVerHistoriaCompleta,
    this.onOrdenMedica,
    this.onReposoMedico,
    this.onInterconsulta,
    this.onInformeMedico,
    this.onConstanciaMedica,
    this.onVitalsActualizados,
    this.onIniciarConsulta,
    this.onMarcarLlegada,
    this.onConsultaFinalizadaConAvance,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    if (citaSeleccionada == null || pacienteSeleccionado == null) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.borderColor),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.person_pin_circle_outlined,
                  size: 44, color: theme.secondaryText.withValues(alpha: 0.6)),
              const SizedBox(height: 10),
              Text(
                isEs
                    ? 'Selecciona un paciente en la agenda para ver su ficha y signos.'
                    : 'Select a patient from the schedule to view their chart and vitals.',
                textAlign: TextAlign.center,
                style: theme.bodyMd.copyWith(color: theme.secondaryText),
              ),
            ],
          ),
        ),
      );
    }

    final p = pacienteSeleccionado!;
    final pDetalle = pacienteDetalleSeleccionado;
    final estadoNorm = CitaEstadoHelper.normalizar(citaSeleccionada?.estado);
    final esEnConsulta = estadoNorm == 'en_consulta';
    final esFinalizada = CitaEstadoHelper.esFinalizada(estadoNorm);
    final esAusente = CitaEstadoHelper.esAusente(estadoNorm);
    final esCancelada = CitaEstadoHelper.esCanceladaORechazada(estadoNorm);
    final llegadaConfirmada = (citaSeleccionada?.llegadaConfirmada == true) ||
        estadoNorm == 'en_espera';
    final ordenLlegada =
        citaSeleccionada?.ordenLlegada ?? citaSeleccionada?.posicionCola;
    final esBorrador = !esFinalizada && citaSeleccionada?.esBorrador == true;
    final alergias = (pDetalle?.data['alergias']?.toString() ??
            p.data['alergias']?.toString() ??
            '')
        .trim();

    String pa = '—', fc = '—', temp = '—', spo2 = '—';
    try {
      Map<String, dynamic>? d;
      final rawSignos = citaSeleccionada?.signosVitales;
      if (rawSignos is Map) {
        d = Map<String, dynamic>.from(rawSignos);
      } else if (citaSeleccionada?.notasMedicas != null &&
          citaSeleccionada!.notasMedicas!.trim().startsWith('{')) {
        final decoded = jsonDecode(citaSeleccionada!.notasMedicas!);
        if (decoded is Map) d = Map<String, dynamic>.from(decoded);
      }
      if (d != null) {
        final paVal = d['pa']?.toString().trim();
        final fcVal = d['fc']?.toString().trim();
        final tempVal = d['temp']?.toString().trim();
        final spo2Val = d['spo2']?.toString().trim();
        if (paVal != null && paVal.isNotEmpty) pa = paVal;
        if (fcVal != null && fcVal.isNotEmpty) fc = fcVal;
        if (tempVal != null && tempVal.isNotEmpty) temp = tempVal;
        if (spo2Val != null && spo2Val.isNotEmpty) spo2 = spo2Val;
      }
    } catch (_) {}

    final sang = pDetalle?.tipoSangre ?? p.data['tipo_sangre']?.toString();
    final tieneSangre = sang != null &&
        sang.trim().isNotEmpty &&
        sang.trim().toLowerCase() != 'desconocido' &&
        sang.trim().toLowerCase() != 'unknown';
    final sangreStr = tieneSangre ? sang.trim() : '—';
    final medicamentosActivos = _obtenerMedicamentosActivos(isEs);

    final idParts = <String>[
      if (p.cedula != null && p.cedula!.trim().isNotEmpty)
        '${isEs ? "C.I." : "ID"}: ${p.cedula!.trim()}',
      if (p.ciudadOrigen != null && p.ciudadOrigen!.trim().isNotEmpty)
        p.ciudadOrigen!.trim(),
    ];

    final statusTitle = esEnConsulta
        ? (isEs ? 'En consulta ahora' : 'In consultation now')
        : esFinalizada
            ? (isEs ? 'Consulta completada' : 'Consultation completed')
            : esAusente
                ? (isEs ? 'Paciente ausente' : 'No-show patient')
                : llegadaConfirmada
                    ? (ordenLlegada != null
                        ? (isEs
                            ? 'En sala de espera · Orden #$ordenLlegada'
                            : 'In waiting room · #$ordenLlegada')
                        : (isEs ? 'En sala de espera' : 'In waiting room'))
                    : (isEs ? 'Paciente seleccionado' : 'Selected patient');

    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: esEnConsulta ? theme.primary : theme.borderColor,
          width: esEnConsulta ? 2.0 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: esEnConsulta
                  ? theme.primaryContainer
                  : (llegadaConfirmada && !esFinalizada
                      ? theme.secondaryContainer
                      : theme.surfaceVariant),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(10)),
              border: Border(bottom: BorderSide(color: theme.borderColor)),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: esEnConsulta
                        ? theme.primary
                        : (esFinalizada
                            ? theme.success
                            : (esAusente ? theme.error : theme.secondary)),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    statusTitle,
                    style: theme.labelMd.copyWith(
                      color: esEnConsulta
                          ? theme.onPrimaryContainer
                          : (llegadaConfirmada && !esFinalizada
                              ? theme.onSecondaryContainer
                              : theme.primaryText),
                    ),
                  ),
                ),
                if (citaSeleccionada?.fechaHora != null)
                  Text(
                    DateFormat('hh:mm a')
                        .format(citaSeleccionada!.fechaHora!.toLocal()),
                    style: theme.labelSm.copyWith(
                      color: esEnConsulta
                          ? theme.onPrimaryContainer
                          : theme.secondaryText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: theme.primaryContainer,
                      backgroundImage:
                          (p.fotoUrl != null && p.fotoUrl!.isNotEmpty)
                              ? NetworkImage(p.fotoUrl!)
                              : null,
                      child: (p.fotoUrl == null || p.fotoUrl!.isEmpty)
                          ? Icon(Icons.person_rounded,
                              color: theme.onPrimaryContainer, size: 24)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.nombre ?? (isEs ? 'Paciente' : 'Patient'),
                            style: theme.titleMd,
                          ),
                          if (idParts.isNotEmpty)
                            Text(
                              idParts.join(' · '),
                              style: theme.bodySm.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (onMarcarLlegada != null &&
                        !llegadaConfirmada &&
                        !esEnConsulta &&
                        !esFinalizada &&
                        !esAusente &&
                        !esCancelada)
                      OutlinedButton.icon(
                        onPressed: () => onMarcarLlegada!(citaSeleccionada!),
                        icon: const Icon(Icons.how_to_reg_rounded, size: 15),
                        label: Text(
                          isEs ? 'Llegó' : 'Check in',
                          style: theme.labelSm.copyWith(color: theme.secondary),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.secondary,
                          side: BorderSide(
                              color: theme.secondary.withValues(alpha: 0.5)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
                if (alergias.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: theme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            size: 15, color: theme.onErrorContainer),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${isEs ? "Alergias" : "Allergies"}: $alergias',
                            style: theme.labelMd
                                .copyWith(color: theme.onErrorContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                // Vitals Box
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.surfaceVariant,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.monitor_heart_outlined,
                                  size: 15, color: theme.primary),
                              const SizedBox(width: 6),
                              Text(
                                isEs
                                    ? 'Signos vitales y grupo'
                                    : 'Vital signs & blood type',
                                style: theme.labelMd
                                    .copyWith(color: theme.secondaryText),
                              ),
                            ],
                          ),
                          InkWell(
                            onTap: () {
                              if (citaSeleccionada != null) {
                                EditVitalsDialog.show(
                                  context,
                                  cita: citaSeleccionada!,
                                  idPaciente: citaSeleccionada!.idPaciente,
                                  initialPA: pa == '—' ? '' : pa,
                                  initialFC: fc == '—' ? '' : fc,
                                  initialTemp: temp == '—' ? '' : temp,
                                  initialSpO2: spo2 == '—' ? '' : spo2,
                                  initialTipoSangre:
                                      tieneSangre ? sangreStr : '',
                                  onVitalsActualizados:
                                      onVitalsActualizados ?? () {},
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.add_alarm_rounded,
                                      size: 14, color: theme.primary),
                                  const SizedBox(width: 4),
                                  Text(
                                    isEs ? 'Toma horaria' : 'Log vitals',
                                    style: theme.labelMd
                                        .copyWith(color: theme.primary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _buildVitalItem(
                            theme,
                            isEs ? 'TA' : 'BP',
                            pa,
                            pa != '—' ? 'mmHg' : '',
                            pa != '—' ? theme.primaryText : theme.secondaryText,
                          ),
                          _buildVitalDivider(theme),
                          _buildVitalItem(
                            theme,
                            isEs ? 'FC' : 'HR',
                            fc,
                            fc != '—' ? (isEs ? 'lpm' : 'bpm') : '',
                            fc != '—' ? theme.primaryText : theme.secondaryText,
                          ),
                          _buildVitalDivider(theme),
                          _buildVitalItem(
                            theme,
                            isEs ? 'Temp.' : 'Temp',
                            temp,
                            temp != '—' ? '°C' : '',
                            temp != '—'
                                ? theme.primaryText
                                : theme.secondaryText,
                          ),
                          _buildVitalDivider(theme),
                          _buildVitalItem(
                            theme,
                            'SpO₂',
                            spo2,
                            spo2 != '—' ? '%' : '',
                            spo2 != '—' ? theme.success : theme.secondaryText,
                          ),
                          _buildVitalDivider(theme),
                          _buildVitalItem(
                            theme,
                            isEs ? 'Grupo' : 'Blood',
                            sangreStr,
                            '',
                            tieneSangre ? theme.error : theme.secondaryText,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.medication_outlined,
                        size: 16, color: theme.secondary),
                    const SizedBox(width: 6),
                    Text(
                      isEs
                          ? 'Tratamiento actual'
                          : 'Current medications',
                      style: theme.labelLg.copyWith(color: theme.primaryText),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (medicamentosActivos.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: theme.secondaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline_rounded,
                            size: 15, color: theme.onSecondaryContainer),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            isEs
                                ? 'Sin medicamentos activos registrados.'
                                : 'No active medications recorded.',
                            style: theme.bodySm.copyWith(
                              color: theme.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: medicamentosActivos
                        .take(2)
                        .map((m) => _buildMedItem(theme, m, isEs))
                        .toList(),
                  ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isEs ? 'Consultas previas' : 'Past consultations',
                      style: theme.labelLg,
                    ),
                    if (historiasPreviasPaciente.isNotEmpty)
                      _buildIaSummaryTrigger(context, theme, isEs),
                  ],
                ),
                const SizedBox(height: 6),
                if (cargandoHistoriaPaciente)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                else if (historiasPreviasPaciente.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Text(
                      isEs
                          ? 'Primera consulta registrada o sin antecedentes previos documentados.'
                          : 'First consultation recorded or no previous history documented.',
                      style: theme.bodySm,
                    ),
                  )
                else
                  Builder(
                    builder: (ctx) {
                      final seenKeys = <String>{};
                      final unicas = <HistoriasClinicasRow>[];
                      for (final h in historiasPreviasPaciente) {
                        final key = (h.idCita != null && h.idCita!.isNotEmpty)
                            ? 'cita_${h.idCita}'
                            : 'id_${h.id}';
                        if (seenKeys.add(key)) {
                          unicas.add(h);
                        }
                      }
                      return Column(
                        children: unicas
                            .take(2)
                            .map((h) =>
                                _buildConsultaPreviaItem(ctx, theme, h, isEs))
                            .toList(),
                      );
                    },
                  ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: (esEnConsulta || esBorrador)
                          ? theme.primary
                          : theme.secondary,
                      foregroundColor: (esEnConsulta || esBorrador)
                          ? theme.onPrimary
                          : theme.onSecondary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: Icon(
                      esFinalizada
                          ? Icons.visibility_outlined
                          : ((esEnConsulta || esBorrador)
                              ? Icons.edit_note_rounded
                              : Icons.medical_services_outlined),
                      size: 18,
                    ),
                    label: Text(
                      esFinalizada
                          ? (isEs
                              ? 'Ver consulta / imprimir documentos'
                              : 'View visit / print documents')
                          : ((esEnConsulta || esBorrador)
                              ? (isEs
                                  ? 'Continuar consulta'
                                  : 'Resume consultation')
                              : (isEs
                                  ? 'Iniciar consulta médica'
                                  : 'Start medical consultation')),
                      style: theme.labelLg.copyWith(
                        color: (esEnConsulta || esBorrador)
                            ? theme.onPrimary
                            : theme.onSecondary,
                      ),
                    ),
                    onPressed: () {
                      if (onIniciarConsulta != null) {
                        onIniciarConsulta!();
                      } else if (citaSeleccionada != null) {
                        final citaId = citaSeleccionada!.id;
                        DoctorConsultationWorkspaceWidget.open(
                          context,
                          idDoctor: idDoctor,
                          cita: citaSeleccionada!,
                          paciente: pacienteSeleccionado,
                          onConsultaFinalizada: () {
                            if (onConsultaFinalizadaConAvance != null) {
                              onConsultaFinalizadaConAvance!(citaId);
                            } else {
                              onVitalsActualizados?.call();
                            }
                          },
                          onVolverConBorrador: () {
                            onVitalsActualizados?.call();
                          },
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildQuickDocBtn(
                      theme: theme,
                      icon: Icons.medication_outlined,
                      iconColor: theme.success,
                      label: isEs ? 'Récipe' : 'Rx',
                      onTap: onAbrirFichaReceta,
                    ),
                    if (onInformeMedico != null)
                      _buildQuickDocBtn(
                        theme: theme,
                        icon: Icons.article_outlined,
                        iconColor: theme.primary,
                        label: isEs ? 'Informe Médico' : 'Medical Report',
                        onTap: onInformeMedico!,
                      ),
                    if (onReposoMedico != null)
                      _buildQuickDocBtn(
                        theme: theme,
                        icon: Icons.hotel_outlined,
                        iconColor: theme.warning,
                        label: isEs ? 'Reposo' : 'Sick leave',
                        onTap: onReposoMedico!,
                      ),
                    if (onConstanciaMedica != null)
                      _buildQuickDocBtn(
                        theme: theme,
                        icon: Icons.verified_outlined,
                        iconColor: theme.info,
                        label: isEs ? 'Constancia' : 'Certificate',
                        onTap: onConstanciaMedica!,
                      ),
                    if (onOrdenMedica != null)
                      _buildQuickDocBtn(
                        theme: theme,
                        icon: Icons.biotech_outlined,
                        iconColor: theme.primary,
                        label: isEs ? 'Orden' : 'Order',
                        onTap: onOrdenMedica!,
                      ),
                    if (onInterconsulta != null)
                      _buildQuickDocBtn(
                        theme: theme,
                        icon: Icons.alt_route_rounded,
                        iconColor: theme.secondary,
                        label: isEs ? 'Interconsulta' : 'Referral',
                        onTap: onInterconsulta!,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.primaryText,
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.history_edu_rounded, size: 16),
                        label: Text(
                          isEs ? 'Historia completa' : 'Full history',
                          style: theme.labelMd,
                        ),
                        onPressed: onVerHistoriaCompleta,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.primary,
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          if (citaSeleccionada != null) {
                            AppointmentStudiesProceduresModal.show(
                              context,
                              cita: citaSeleccionada!,
                              paciente: pacienteSeleccionado,
                              idDoctor: idDoctor,
                              idUsuarioOperador: idDoctor,
                              onHorariosRecalculados:
                                  onVitalsActualizados ?? () {},
                            );
                          }
                        },
                        icon: const Icon(Icons.biotech_rounded, size: 16),
                        label: Text(
                          isEs ? 'Estudios / turnos' : 'Studies / slots',
                          style: theme.labelMd.copyWith(color: theme.primary),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickDocBtn({
    required FlutterFlowTheme theme,
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.primaryText,
        side: BorderSide(color: theme.borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: Icon(icon, size: 15, color: iconColor),
      label: Text(label, style: theme.labelMd),
      onPressed: onTap,
    );
  }

  Widget _buildMedItem(
      FlutterFlowTheme theme, Map<String, String> m, bool isEs) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.successContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.medication_rounded,
              size: 16, color: theme.onSuccessContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m['medicamento']!,
                  style: theme.labelMd
                      .copyWith(color: theme.onSuccessContainer),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${isEs ? "Prescrito" : "Prescribed"}: ${m['fecha']}',
                  style: theme.bodySm.copyWith(
                    fontSize: 11,
                    color: theme.onSuccessContainer.withValues(alpha: 0.8),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: theme.cardSurface.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              m['tiempo']!,
              style: theme.labelSm.copyWith(
                fontSize: 10.5,
                color: theme.onSuccessContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConsultaPreviaItem(BuildContext context, FlutterFlowTheme theme,
      HistoriasClinicasRow h, bool isEs) {
    final fechaStr = DateFormat('dd/MM/yyyy').format(h.fechaEfectiva.toLocal());
    final diag = (h.diagnostico ?? '').trim();
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: theme.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            title: Row(
              children: [
                Icon(Icons.history_edu_rounded,
                    color: theme.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${isEs ? "Consulta del" : "Visit on"} $fechaStr',
                    style: theme.headlineMd,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (h.motivoConsulta?.isNotEmpty ?? false) ...[
                    Text(isEs ? 'Motivo:' : 'Reason:', style: theme.labelMd),
                    Text(h.motivoConsulta!, style: theme.bodyMd),
                    const SizedBox(height: 8),
                  ],
                  if (h.sintomas?.isNotEmpty ?? false) ...[
                    Text(isEs ? 'Síntomas:' : 'Symptoms:',
                        style: theme.labelMd),
                    Text(h.sintomas!, style: theme.bodyMd),
                    const SizedBox(height: 8),
                  ],
                  if (h.examenFisico?.isNotEmpty ?? false) ...[
                    Text(isEs ? 'Examen físico:' : 'Physical exam:',
                        style: theme.labelMd),
                    Text(h.examenFisico!, style: theme.bodyMd),
                    const SizedBox(height: 8),
                  ],
                  if (diag.isNotEmpty) ...[
                    Text(isEs ? 'Diagnóstico:' : 'Diagnosis:',
                        style: theme.labelMd),
                    Text(diag,
                        style: theme.bodyMd
                            .copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                  ],
                  if (h.tratamiento?.isNotEmpty ?? false) ...[
                    Text(isEs ? 'Tratamiento:' : 'Treatment:',
                        style: theme.labelMd),
                    Text(h.tratamiento!, style: theme.bodyMd),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(isEs ? 'Cerrar' : 'Close'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  onVerHistoriaCompleta();
                },
                child: Text(isEs ? 'Ver historia completa' : 'Full history'),
              ),
            ],
          ),
        );
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.borderColor),
        ),
        child: Row(
          children: [
            Icon(Icons.description_outlined, size: 15, color: theme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                diag.isNotEmpty
                    ? '$fechaStr · $diag'
                    : '${isEs ? "Consulta del" : "Visit on"} $fechaStr',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.labelMd.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.open_in_new_rounded,
                size: 13, color: theme.secondaryText),
          ],
        ),
      ),
    );
  }

  List<Map<String, String>> _obtenerMedicamentosActivos(bool isEs) {
    final List<Map<String, String>> result = [];
    for (final h in historiasPreviasPaciente) {
      String med = '', tiempo = '';
      final fechaStr = DateFormat('dd/MM/yyyy').format(h.createdAt);
      if (h.datosHistoriaJson is Map) {
        final map = h.datosHistoriaJson as Map;
        med = map['medicamentos']?.toString() ?? '';
        tiempo = map['tiempo_tratamiento']?.toString() ?? '';
      }
      if (med.isEmpty && h.tratamiento != null && h.tratamiento!.isNotEmpty) {
        final trat = h.tratamiento!;
        for (final part in trat.split('|')) {
          final t = part.trim();
          if (t.startsWith('Medicamentos:')) {
            med = t.replaceFirst('Medicamentos:', '').trim();
          }
          if (t.startsWith('Duración:')) {
            tiempo = t.replaceFirst('Duración:', '').trim();
          }
        }
        if (med.isEmpty) med = trat;
      }
      if (med.isNotEmpty) {
        result.add({
          'medicamento': med,
          'tiempo': tiempo.isNotEmpty
              ? tiempo
              : (isEs ? 'Según indicación' : 'As directed'),
          'fecha': fechaStr,
        });
      }
    }
    return result;
  }

  Widget _buildVitalItem(FlutterFlowTheme theme, String label, String value,
          String unit, Color color) =>
      Expanded(
        child: Column(
          children: [
            Text(
              label,
              style: theme.labelSm.copyWith(fontSize: 10.5),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: theme.labelLg.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (unit.isNotEmpty)
              Text(
                unit,
                style: theme.bodySm.copyWith(fontSize: 10),
              ),
          ],
        ),
      );

  Widget _buildVitalDivider(FlutterFlowTheme theme) => Container(
        width: 1,
        height: 28,
        color: theme.borderColor,
        margin: const EdgeInsets.symmetric(horizontal: 2),
      );

  Widget _buildIaSummaryTrigger(
      BuildContext context, FlutterFlowTheme theme, bool isEs) {
    final hasKey = GeminiAiService.instance.hasKey;
    return InkWell(
      onTap: () {
        if (!hasKey) {
          DoctorGeminiConfigDialog.show(context);
          return;
        }
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: theme.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            title: Row(
              children: [
                Icon(Icons.auto_awesome_rounded,
                    color: theme.secondary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isEs
                        ? 'Resumen clínico con IA'
                        : 'AI Clinical Summary',
                    style: theme.titleMd,
                  ),
                ),
              ],
            ),
            content: FutureBuilder<String?>(
              future: GeminiAiService.instance.summarizePatientHistory(
                historiasPreviasPaciente,
                patientName: pacienteSeleccionado?.nombre,
                patientCedula: pacienteSeleccionado?.cedula,
                patientPhone: pacienteSeleccionado?.telefono,
                patientEmail: pacienteSeleccionado?.email,
              ),
              builder: (ctx, snap) =>
                  snap.connectionState == ConnectionState.waiting
                      ? const SizedBox(
                          height: 60,
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : SingleChildScrollView(
                          child: Text(
                            snap.data ??
                                (isEs
                                    ? 'Sin información suficiente para resumir.'
                                    : 'Not enough information to summarize.'),
                            style: theme.bodyMd,
                          ),
                        ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isEs ? 'Cerrar' : 'Close'),
              ),
            ],
          ),
        );
      },
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: hasKey ? theme.secondaryContainer : theme.surfaceVariant,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 13,
              color:
                  hasKey ? theme.onSecondaryContainer : theme.secondaryText,
            ),
            const SizedBox(width: 4),
            Text(
              hasKey
                  ? (isEs ? 'Resumen IA' : 'AI Summary')
                  : (isEs ? 'Configurar IA' : 'Setup AI'),
              style: theme.labelSm.copyWith(
                fontSize: 10.5,
                color: hasKey
                    ? theme.onSecondaryContainer
                    : theme.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
