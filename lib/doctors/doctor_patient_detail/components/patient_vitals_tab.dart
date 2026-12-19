import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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

  Widget _buildVitalCard(
      FlutterFlowTheme theme, String label, String valor, String unidad, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: theme.isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: theme.isDark ? 0.42 : 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: theme.isDark ? 0.25 : 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.secondaryText,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        valor.isNotEmpty ? valor : '--',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.mooli(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.primaryText,
                        ),
                      ),
                    ),
                    if (unidad.isNotEmpty && valor.isNotEmpty) ...[
                      const SizedBox(width: 3),
                      Text(
                        unidad,
                        style: TextStyle(fontSize: 10.5, color: theme.secondaryText),
                      ),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. ÚLTIMOS SIGNOS VITALES DE CONSULTA
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEs ? 'SIGNOS VITALES DE CONSULTA' : 'CONSULTATION VITAL SIGNS',
                      style: GoogleFonts.mooli(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: theme.primaryText,
                      ),
                    ),
                    if (ultimoSigno != null)
                      Text(
                        '${isEs ? "Último registro" : "Last recorded"}: ${DateFormat('dd/MM/yyyy HH:mm').format(ultimoSigno.fecha.toLocal())}',
                        style: TextStyle(fontSize: 11, color: theme.secondaryText),
                      ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onActualizarSignos,
                icon: const Icon(Icons.edit_note, size: 16),
                label: Text(isEs ? 'Registrar Signos' : 'Record Vitals'),
                style: TextButton.styleFrom(
                  foregroundColor: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (ultimoSigno == null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.surfaceTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.borderColor),
              ),
              child: Center(
                child: Text(
                  isEs
                      ? 'Aún no se han registrado signos vitales en consulta para este paciente.'
                      : 'No consultation vital signs have been recorded for this patient yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: theme.secondaryText),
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
              childAspectRatio: 2.1,
              children: [
                _buildVitalCard(
                  theme,
                  isEs ? 'Presión Arterial' : 'Blood Pressure',
                  ultimoSigno.pa,
                  ultimoSigno.pa.toLowerCase().contains('mmhg') ? '' : 'mmHg',
                  Icons.favorite_rounded,
                  const Color(0xFFE11D48),
                ),
                _buildVitalCard(
                  theme,
                  isEs ? 'Frec. Cardíaca' : 'Heart Rate',
                  ultimoSigno.fc,
                  ultimoSigno.fc.toLowerCase().contains('lpm') || ultimoSigno.fc.toLowerCase().contains('bpm')
                      ? ''
                      : (isEs ? 'lpm' : 'bpm'),
                  Icons.monitor_heart_rounded,
                  const Color(0xFFEA580C),
                ),
                _buildVitalCard(
                  theme,
                  isEs ? 'Temperatura' : 'Temperature',
                  ultimoSigno.temp,
                  ultimoSigno.temp.contains('°') ? '' : '°C',
                  Icons.thermostat_rounded,
                  const Color(0xFFD97706),
                ),
                _buildVitalCard(
                  theme,
                  isEs ? 'Saturación SpO2' : 'SpO2 Saturation',
                  ultimoSigno.spo2,
                  ultimoSigno.spo2.contains('%') ? '' : '%',
                  Icons.air_rounded,
                  const Color(0xFF0284C7),
                ),
                if (ultimoSigno.tieneAntropometria) ...[
                  _buildVitalCard(
                    theme,
                    isEs ? 'Frec. Respiratoria' : 'Resp. Rate',
                    ultimoSigno.fr,
                    ultimoSigno.fr.toLowerCase().contains('rpm') ? '' : 'rpm',
                    Icons.wind_power_rounded,
                    const Color(0xFF0D9488),
                  ),
                  _buildVitalCard(
                    theme,
                    isEs ? 'Peso' : 'Weight',
                    ultimoSigno.peso,
                    ultimoSigno.peso.toLowerCase().contains('kg') ? '' : 'kg',
                    Icons.monitor_weight_outlined,
                    const Color(0xFF4F46E5),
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
                    const Color(0xFF7C3AED),
                  ),
                  _buildVitalCard(
                    theme,
                    isEs ? 'IMC' : 'BMI',
                    ultimoSigno.imc,
                    '',
                    Icons.calculate_outlined,
                    const Color(0xFF059669),
                  ),
                ],
              ],
            ),
            if (historialSignos.length > 1) ...[
              const SizedBox(height: 14),
              Text(
                isEs
                    ? 'HISTORIAL CRONOLÓGICO (${historialSignos.length} registros)'
                    : 'CHRONOLOGICAL HISTORY (${historialSignos.length} records)',
                style: GoogleFonts.mooli(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: theme.secondaryText,
                ),
              ),
              const SizedBox(height: 8),
              ...historialSignos.take(6).map((r) {
                final fStr = DateFormat('dd/MM/yyyy HH:mm').format(r.fecha.toLocal());
                final resumen = [
                  if (r.pa.isNotEmpty) '${isEs ? "PA" : "BP"}: ${r.pa}',
                  if (r.fc.isNotEmpty) '${isEs ? "FC" : "HR"}: ${r.fc}',
                  if (r.temp.isNotEmpty) 'T: ${r.temp}',
                  if (r.spo2.isNotEmpty) 'SpO2: ${r.spo2}',
                  if (r.fr.isNotEmpty) '${isEs ? "FR" : "RR"}: ${r.fr}',
                  if (r.peso.isNotEmpty) '${isEs ? "Peso" : "Weight"}: ${r.peso}',
                  if (r.talla.isNotEmpty) '${isEs ? "Talla" : "Height"}: ${r.talla}',
                  if (r.imc.isNotEmpty) '${isEs ? "IMC" : "BMI"}: ${r.imc}',
                ].join('  •  ');
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.cardSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timeline_rounded, size: 16, color: Color(0xFF0284C7)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$fStr  (${r.origen})',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: theme.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              resumen,
                              style: TextStyle(fontSize: 12, color: theme.primaryText),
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

          const SizedBox(height: 22),

          // 2. VALORACIÓN DE TRIAJE PRECONSULTA
          Text(
            isEs ? 'VALORACIÓN DE TRIAJE PRECONSULTA' : 'PRE-VISIT TRIAGE ASSESSMENT',
            style: GoogleFonts.mooli(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: theme.primaryText,
            ),
          ),
          const SizedBox(height: 10),

          if (t == null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.surfaceTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.borderColor),
              ),
              child: Center(
                child: Text(
                  isEs
                      ? 'No se ha registrado triaje preconsulta para este paciente.'
                      : 'No pre-visit triage recorded for this patient.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: theme.secondaryText),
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
              childAspectRatio: 2.1,
              children: [
                _buildVitalCard(
                  theme,
                  isEs ? 'Nivel de Urgencia' : 'Urgency Level',
                  t.nivelUrgencia ?? 'Normal',
                  '',
                  Icons.priority_high,
                  t.nivelUrgencia == 'alta'
                      ? const Color(0xFFE11D48)
                      : const Color(0xFF2563EB),
                ),
                _buildVitalCard(
                  theme,
                  isEs ? 'Hospitalización' : 'Hospitalization',
                  t.requiereHospital == true
                      ? (isEs ? 'Requiere' : 'Required')
                      : (isEs ? 'No requiere' : 'Not required'),
                  '',
                  Icons.local_hospital_outlined,
                  const Color(0xFF0D9488),
                ),
              ],
            ),
            if (t.descripcionSintomas != null && t.descripcionSintomas!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.surfaceTint,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEs ? 'SÍNTOMAS REPORTADOS EN PRECONSULTA:' : 'PRE-VISIT REPORTED SYMPTOMS:',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: theme.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.descripcionSintomas!,
                      style: TextStyle(fontSize: 12, color: theme.primaryText),
                    ),
                  ],
                ),
              ),
            ],
          ],

          const SizedBox(height: 22),

          // 3. ANTECEDENTES MÉDICOS Y GRUPO SANGUÍNEO
          Text(
            isEs ? 'ANTECEDENTES MÉDICOS' : 'MEDICAL HISTORY',
            style: GoogleFonts.mooli(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: theme.primaryText,
            ),
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(14),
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
                  isEs ? 'Grupo Sanguíneo:' : 'Blood Type:',
                  (tipoSangre != null && tipoSangre.isNotEmpty)
                      ? tipoSangre
                      : (isEs ? 'No especificado' : 'Not specified'),
                ),
                Divider(height: 16, color: theme.borderColor),
                _buildAntecedenteFila(
                  theme,
                  isEs ? 'Alergias Conocidas:' : 'Known Allergies:',
                  (alergias != null && alergias.isNotEmpty)
                      ? alergias
                      : (isEs ? 'Sin alergias registradas.' : 'No known allergies recorded.'),
                ),
                Divider(height: 16, color: theme.borderColor),
                _buildAntecedenteFila(
                  theme,
                  isEs ? 'Patológicos / Crónicos / Quirúrgicos:' : 'Chronic / Surgical Conditions:',
                  (antecedentes != null && antecedentes.isNotEmpty)
                      ? antecedentes
                      : (isEs ? 'Sin antecedentes crónicos consignados.' : 'No chronic conditions recorded.'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAntecedenteFila(FlutterFlowTheme theme, String label, String valor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: theme.secondaryText,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          style: TextStyle(fontSize: 12, color: theme.primaryText),
        ),
      ],
    );
  }
}
