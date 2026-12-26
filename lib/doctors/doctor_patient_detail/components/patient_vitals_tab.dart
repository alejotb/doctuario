import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';

class _VitalRecord {
  final DateTime fecha;
  final String origen;
  final String pa;
  final String fc;
  final String temp;
  final String spo2;
  final String fr;
  final String peso;
  final String talla;
  final String imc;

  const _VitalRecord({
    required this.fecha,
    required this.origen,
    required this.pa,
    required this.fc,
    required this.temp,
    required this.spo2,
    this.fr = '',
    this.peso = '',
    this.talla = '',
    this.imc = '',
  });

  bool get tieneDatos =>
      pa.isNotEmpty ||
      fc.isNotEmpty ||
      temp.isNotEmpty ||
      spo2.isNotEmpty ||
      fr.isNotEmpty ||
      peso.isNotEmpty ||
      talla.isNotEmpty ||
      imc.isNotEmpty;

  bool get tieneAntropometria =>
      fr.isNotEmpty || peso.isNotEmpty || talla.isNotEmpty || imc.isNotEmpty;
}

/// Componente modular: Pestaña de Signos Vitales de Consulta, Historial Cronológico y Triaje Preconsulta.
class PatientVitalsTab extends StatelessWidget {
  final TriageConsultasRow? ultimoTriage;
  final List<HistoriasClinicasRow> historias;
  final List<CitasRow> citas;
  final UsuariosRow? paciente;
  final VoidCallback onActualizarSignos;

  const PatientVitalsTab({
    super.key,
    required this.ultimoTriage,
    this.historias = const [],
    this.citas = const [],
    this.paciente,
    required this.onActualizarSignos,
  });

  static _VitalRecord? _parseMapVitals(
    dynamic raw,
    DateTime fecha,
    String origen,
  ) {
    Map<String, dynamic>? m;
    if (raw is Map) {
      m = Map<String, dynamic>.from(raw);
    } else if (raw is String && raw.trim().startsWith('{')) {
      try {
        final dec = jsonDecode(raw.trim());
        if (dec is Map) m = Map<String, dynamic>.from(dec);
      } catch (_) {}
    }
    if (m == null) return null;
    final rec = _VitalRecord(
      fecha: fecha,
      origen: origen,
      pa: (m['pa']?.toString() ?? '').trim(),
      fc: (m['fc']?.toString() ?? '').trim(),
      temp: (m['temp']?.toString() ?? '').trim(),
      spo2: (m['spo2']?.toString() ?? '').trim(),
      fr: (m['fr']?.toString() ?? '').trim(),
      peso: (m['peso']?.toString() ?? '').trim(),
      talla: (m['talla']?.toString() ?? '').trim(),
      imc: (m['imc']?.toString() ?? '').trim(),
    );
    return rec.tieneDatos ? rec : null;
  }

  static _VitalRecord? _parseTextVitals(
    String? examenFisico,
    DateTime fecha,
    String origen,
  ) {
    if (examenFisico == null || examenFisico.trim().isEmpty) return null;
    String pa = '', fc = '', temp = '', spo2 = '', fr = '', peso = '', talla = '', imc = '';
    for (final part in examenFisico.split('|')) {
      final p = part.trim();
      final up = p.toUpperCase();
      if (up.startsWith('PA:')) {
        pa = p.substring(3).trim();
      } else if (up.startsWith('FC:')) {
        fc = p.substring(3).trim();
      } else if (up.startsWith('T:')) {
        temp = p.substring(2).trim();
      } else if (up.startsWith('SPO2:')) {
        spo2 = p.substring(5).trim();
      } else if (up.startsWith('FR:')) {
        fr = p.substring(3).trim();
      } else if (up.startsWith('PESO:')) {
        peso = p.substring(5).trim();
      } else if (up.startsWith('TALLA:')) {
        talla = p.substring(6).trim();
      } else if (up.startsWith('IMC:')) {
        imc = p.substring(4).trim();
      }
    }
    final rec = _VitalRecord(
      fecha: fecha,
      origen: origen,
      pa: pa,
      fc: fc,
      temp: temp,
      spo2: spo2,
      fr: fr,
      peso: peso,
      talla: talla,
      imc: imc,
    );
    return rec.tieneDatos ? rec : null;
  }

  List<_VitalRecord> _extraerHistorialSignos(bool isEs) {
    final registros = <_VitalRecord>[];
    final seenCitaIds = <String>{};
    final origenConsulta = isEs ? 'Consulta clínica' : 'Clinical visit';
    final origenCita = isEs ? 'Signos de cita' : 'Appointment vitals';

    for (final h in historias) {
      final rec = _parseMapVitals(h.signosVitales, h.createdAt, origenConsulta) ??
          _parseTextVitals(h.examenFisico, h.createdAt, origenConsulta);
      if (rec != null) {
        registros.add(rec);
        if (h.idCita != null && h.idCita!.isNotEmpty) {
          seenCitaIds.add(h.idCita!);
        }
      }
    }

    for (final c in citas) {
      if (seenCitaIds.contains(c.id)) continue;
      final fecha = c.fechaHora ?? c.createdAt;
      final rec = _parseMapVitals(c.signosVitales, fecha, origenCita) ??
          _parseMapVitals(c.notasMedicas, fecha, origenCita);
      if (rec != null) {
        registros.add(rec);
      }
    }

    registros.sort((a, b) => b.fecha.compareTo(a.fecha));
    return registros;
  }

  Widget _buildVitalCard(FlutterFlowTheme theme, String label, String valor,
      String unidad, IconData icon, Color iconBg, Color iconFg) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconFg, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label, style: theme.labelSm, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        valor.isNotEmpty ? valor : '—',
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleMd.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (unidad.isNotEmpty && valor.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Text(unidad, style: theme.bodySm.copyWith(fontSize: 11)),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final t = ultimoTriage;
    final historialSignos = _extraerHistorialSignos(isEs);
    final ultimoSigno = historialSignos.isNotEmpty ? historialSignos.first : null;

    final tipoSangre = paciente?.data['tipo_sangre']?.toString().trim();
    final alergias = paciente?.data['alergias']?.toString().trim();
    final antecedentes = paciente?.data['antecedentes']?.toString().trim();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEs
                              ? 'Signos vitales de consulta'
                              : 'Consultation vital signs',
                          style: theme.titleMd,
                        ),
                        if (ultimoSigno != null)
                          Text(
                            '${isEs ? "Último registro" : "Last recorded"}: ${DateFormat('dd/MM/yyyy HH:mm').format(ultimoSigno.fecha.toLocal())}',
                            style: theme.bodySm.copyWith(
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: onActualizarSignos,
                    icon: const Icon(Icons.edit_note_rounded, size: 16),
                    label: Text(
                      isEs ? 'Registrar signos' : 'Record vitals',
                      style: theme.labelMd.copyWith(color: theme.primary),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.primary,
                      side: BorderSide(color: theme.borderColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (ultimoSigno == null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Center(
                    child: Text(
                      isEs
                          ? 'Aún no se han registrado signos vitales en consulta.'
                          : 'No consultation vital signs recorded yet.',
                      textAlign: TextAlign.center,
                      style: theme.bodySm,
                    ),
                  ),
                )
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 760 ? 4 : 2;
                    return GridView.count(
                      crossAxisCount: cols,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: cols == 4 ? 2.2 : 2.1,
                      children: [
                        _buildVitalCard(
                          theme,
                          isEs ? 'Presión arterial' : 'Blood pressure',
                          ultimoSigno.pa,
                          ultimoSigno.pa.toLowerCase().contains('mmhg') ? '' : 'mmHg',
                          Icons.favorite_outline_rounded,
                          theme.errorContainer,
                          theme.onErrorContainer,
                        ),
                        _buildVitalCard(
                          theme,
                          isEs ? 'Frec. cardíaca' : 'Heart rate',
                          ultimoSigno.fc,
                          ultimoSigno.fc.toLowerCase().contains('lpm') ||
                                  ultimoSigno.fc.toLowerCase().contains('bpm')
                              ? ''
                              : (isEs ? 'lpm' : 'bpm'),
                          Icons.monitor_heart_outlined,
                          theme.warningContainer,
                          theme.onWarningContainer,
                        ),
                        _buildVitalCard(
                          theme,
                          isEs ? 'Temperatura' : 'Temperature',
                          ultimoSigno.temp,
                          ultimoSigno.temp.contains('°') ? '' : '°C',
                          Icons.thermostat_outlined,
                          theme.warningContainer,
                          theme.onWarningContainer,
                        ),
                        _buildVitalCard(
                          theme,
                          'SpO₂',
                          ultimoSigno.spo2,
                          ultimoSigno.spo2.contains('%') ? '' : '%',
                          Icons.air_rounded,
                          theme.primaryContainer,
                          theme.onPrimaryContainer,
                        ),
                        if (ultimoSigno.tieneAntropometria) ...[
                          _buildVitalCard(
                            theme,
                            isEs ? 'Frec. resp.' : 'Resp. rate',
                            ultimoSigno.fr,
                            ultimoSigno.fr.toLowerCase().contains('rpm') ? '' : 'rpm',
                            Icons.wind_power_rounded,
                            theme.secondaryContainer,
                            theme.onSecondaryContainer,
                          ),
                          _buildVitalCard(
                            theme,
                            isEs ? 'Peso' : 'Weight',
                            ultimoSigno.peso,
                            ultimoSigno.peso.toLowerCase().contains('kg') ? '' : 'kg',
                            Icons.monitor_weight_outlined,
                            theme.infoContainer,
                            theme.onInfoContainer,
                          ),
                          _buildVitalCard(
                            theme,
                            isEs ? 'Talla' : 'Height',
                            ultimoSigno.talla,
                            ultimoSigno.talla.toLowerCase().contains('cm') ||
                                    ultimoSigno.talla.toLowerCase().contains('m')
                                ? ''
                                : 'cm',
                            Icons.height_rounded,
                            theme.surfaceVariant,
                            theme.primaryText,
                          ),
                          _buildVitalCard(
                            theme,
                            isEs ? 'IMC' : 'BMI',
                            ultimoSigno.imc,
                            '',
                            Icons.calculate_outlined,
                            theme.successContainer,
                            theme.onSuccessContainer,
                          ),
                        ],
                      ],
                    );
                  },
                ),
                if (historialSignos.length > 1) ...[
                  const SizedBox(height: 16),
                  Text(
                    isEs
                        ? 'Historial cronológico (${historialSignos.length} registros)'
                        : 'Chronological history (${historialSignos.length} records)',
                    style: theme.labelLg,
                  ),
                  const SizedBox(height: 8),
                  ...historialSignos.take(6).map((r) {
                    final fStr =
                        DateFormat('dd/MM/yyyy HH:mm').format(r.fecha.toLocal());
                    final resumen = [
                      if (r.pa.isNotEmpty) '${isEs ? "PA" : "BP"}: ${r.pa}',
                      if (r.fc.isNotEmpty) '${isEs ? "FC" : "HR"}: ${r.fc}',
                      if (r.temp.isNotEmpty) 'T: ${r.temp}',
                      if (r.spo2.isNotEmpty) 'SpO₂: ${r.spo2}',
                      if (r.fr.isNotEmpty) '${isEs ? "FR" : "RR"}: ${r.fr}',
                      if (r.peso.isNotEmpty) '${isEs ? "Peso" : "Weight"}: ${r.peso}',
                      if (r.talla.isNotEmpty) '${isEs ? "Talla" : "Height"}: ${r.talla}',
                      if (r.imc.isNotEmpty) '${isEs ? "IMC" : "BMI"}: ${r.imc}',
                    ].join(' · ');
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: theme.cardSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.borderColor),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.timeline_rounded,
                              size: 16, color: theme.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$fStr (${r.origen})',
                                  style: theme.labelSm.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  resumen,
                                  style: theme.bodyMd.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],

              const SizedBox(height: 24),
              Text(
                isEs
                    ? 'Valoración de triaje preconsulta'
                    : 'Pre-visit triage assessment',
                style: theme.titleMd,
              ),
              const SizedBox(height: 10),

              if (t == null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Center(
                    child: Text(
                      isEs
                          ? 'No se ha registrado triaje preconsulta para este paciente.'
                          : 'No pre-visit triage recorded for this patient.',
                      textAlign: TextAlign.center,
                      style: theme.bodySm,
                    ),
                  ),
                )
              else ...[
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 2.3,
                  children: [
                    _buildVitalCard(
                      theme,
                      isEs ? 'Nivel de urgencia' : 'Urgency level',
                      t.nivelUrgencia ?? 'Normal',
                      '',
                      Icons.priority_high_rounded,
                      t.nivelUrgencia == 'alta'
                          ? theme.errorContainer
                          : theme.primaryContainer,
                      t.nivelUrgencia == 'alta'
                          ? theme.onErrorContainer
                          : theme.onPrimaryContainer,
                    ),
                    _buildVitalCard(
                      theme,
                      isEs ? 'Hospitalización' : 'Hospitalization',
                      t.requiereHospital == true
                          ? (isEs ? 'Requiere' : 'Required')
                          : (isEs ? 'No requiere' : 'Not required'),
                      '',
                      Icons.local_hospital_outlined,
                      theme.secondaryContainer,
                      theme.onSecondaryContainer,
                    ),
                  ],
                ),
                if (t.descripcionSintomas != null &&
                    t.descripcionSintomas!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.surfaceVariant,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEs
                              ? 'Síntomas reportados en preconsulta'
                              : 'Pre-visit reported symptoms',
                          style: theme.labelMd
                              .copyWith(color: theme.secondaryText),
                        ),
                        const SizedBox(height: 4),
                        Text(t.descripcionSintomas!, style: theme.bodyMd),
                      ],
                    ),
                  ),
                ],
              ],

              const SizedBox(height: 24),
              Text(
                isEs ? 'Antecedentes médicos' : 'Medical history',
                style: theme.titleMd,
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildAntecedenteFila(
                      theme,
                      isEs ? 'Grupo sanguíneo' : 'Blood type',
                      (tipoSangre != null && tipoSangre.isNotEmpty)
                          ? tipoSangre
                          : (isEs ? 'No especificado' : 'Not specified'),
                    ),
                    Divider(height: 20, color: theme.borderColor),
                    _buildAntecedenteFila(
                      theme,
                      isEs ? 'Alergias conocidas' : 'Known allergies',
                      (alergias != null && alergias.isNotEmpty)
                          ? alergias
                          : (isEs
                              ? 'Sin alergias registradas.'
                              : 'No known allergies recorded.'),
                      highlightError:
                          alergias != null && alergias.isNotEmpty,
                    ),
                    Divider(height: 20, color: theme.borderColor),
                    _buildAntecedenteFila(
                      theme,
                      isEs
                          ? 'Patológicos / crónicos / quirúrgicos'
                          : 'Chronic / surgical conditions',
                      (antecedentes != null && antecedentes.isNotEmpty)
                          ? antecedentes
                          : (isEs
                              ? 'Sin antecedentes crónicos consignados.'
                              : 'No chronic conditions recorded.'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAntecedenteFila(
      FlutterFlowTheme theme, String label, String valor,
      {bool highlightError = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.labelMd.copyWith(color: theme.secondaryText)),
        const SizedBox(height: 4),
        Text(
          valor,
          style: theme.bodyMd.copyWith(
            color: highlightError ? theme.error : theme.primaryText,
            fontWeight: highlightError ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
