import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';

/// Diálogo interactivo para registrar o editar los signos vitales del paciente y su grupo sanguíneo.
class EditVitalsDialog extends StatefulWidget {
  final CitasRow cita;
  final String? idPaciente;
  final String? initialPA;
  final String? initialFC;
  final String? initialTemp;
  final String? initialSpO2;
  final String? initialTipoSangre;
  final VoidCallback onVitalsActualizados;

  const EditVitalsDialog({
    super.key,
    required this.cita,
    required this.idPaciente,
    this.initialPA,
    this.initialFC,
    this.initialTemp,
    this.initialSpO2,
    this.initialTipoSangre,
    required this.onVitalsActualizados,
  });

  static Future<void> show(
    BuildContext context, {
    required CitasRow cita,
    required String? idPaciente,
    String? initialPA,
    String? initialFC,
    String? initialTemp,
    String? initialSpO2,
    String? initialTipoSangre,
    required VoidCallback onVitalsActualizados,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => EditVitalsDialog(
        cita: cita,
        idPaciente: idPaciente,
        initialPA: initialPA,
        initialFC: initialFC,
        initialTemp: initialTemp,
        initialSpO2: initialSpO2,
        initialTipoSangre: initialTipoSangre,
        onVitalsActualizados: onVitalsActualizados,
      ),
    );
  }

  @override
  State<EditVitalsDialog> createState() => _EditVitalsDialogState();
}

class _EditVitalsDialogState extends State<EditVitalsDialog> {
  late final TextEditingController _paCtrl;
  late final TextEditingController _fcCtrl;
  late final TextEditingController _tempCtrl;
  late final TextEditingController _spo2Ctrl;
  String? _tipoSangre;
  bool _isSaving = false;

  static const List<String> _tiposSangre = [
    'Desconocido', 'O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'
  ];

  @override
  void initState() {
    super.initState();
    _paCtrl = TextEditingController(text: widget.initialPA ?? '');
    _fcCtrl = TextEditingController(text: widget.initialFC ?? '');
    _tempCtrl = TextEditingController(text: widget.initialTemp ?? '');
    _spo2Ctrl = TextEditingController(text: widget.initialSpO2 ?? '');
    _tipoSangre = widget.initialTipoSangre;
    if (_tipoSangre == null || !_tiposSangre.contains(_tipoSangre)) {
      _tipoSangre = 'Desconocido';
    }
  }

  @override
  void dispose() {
    _paCtrl.dispose();
    _fcCtrl.dispose();
    _tempCtrl.dispose();
    _spo2Ctrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final isEs = context.isEs;
    setState(() => _isSaving = true);
    try {
      final docClient = DualDatabaseConfig.instance.doctorClient;

      // 1. Armar payload de signos vitales leyendo primero de signos_vitales (con fallback a notas_medicas legado)
      Map<String, dynamic> vitalsMap = {};
      final rawSignos = widget.cita.signosVitales;
      if (rawSignos is Map) {
        vitalsMap = Map<String, dynamic>.from(rawSignos);
      } else {
        try {
          if (widget.cita.notasMedicas != null && widget.cita.notasMedicas!.trim().startsWith('{')) {
            final decoded = jsonDecode(widget.cita.notasMedicas!);
            if (decoded is Map<String, dynamic>) vitalsMap = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }

      if (_paCtrl.text.trim().isNotEmpty) {
        vitalsMap['pa'] = _paCtrl.text.trim();
      } else {
        vitalsMap.remove('pa');
      }
      if (_fcCtrl.text.trim().isNotEmpty) {
        vitalsMap['fc'] = _fcCtrl.text.trim();
      } else {
        vitalsMap.remove('fc');
      }
      if (_tempCtrl.text.trim().isNotEmpty) {
        vitalsMap['temp'] = _tempCtrl.text.trim();
      } else {
        vitalsMap.remove('temp');
      }
      if (_spo2Ctrl.text.trim().isNotEmpty) {
        vitalsMap['spo2'] = _spo2Ctrl.text.trim();
      } else {
        vitalsMap.remove('spo2');
      }
      vitalsMap['updated_at'] = DateTime.now().toUtc().toIso8601String();

      // Guardar signos en columna JSONB dedicada dejando libre notas_medicas
      await docClient.from('citas').update({
        'signos_vitales': vitalsMap,
      }).eq('id', widget.cita.id);

      // 2. Guardar grupo sanguíneo en el paciente
      final sangVal = _tipoSangre == 'Desconocido' ? null : _tipoSangre;
      if (widget.idPaciente != null && widget.idPaciente!.isNotEmpty) {
        try {
          await docClient.from('pacientes').update({
            'tipo_sangre': sangVal,
          }).eq('id', widget.idPaciente!);
        } catch (_) {}

        try {
          await docClient.from('usuarios').update({
            'tipo_sangre': sangVal,
          }).eq('id', widget.idPaciente!);
        } catch (_) {}
      }

      widget.onVitalsActualizados();

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs
                ? '✅ Signos vitales y grupo sanguíneo actualizados.'
                : '✅ Vital signs and blood type updated.'),
            backgroundColor: const Color(0xFF059669),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${isEs ? "Error al guardar signos" : "Error saving vitals"}: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildField({
    required FlutterFlowTheme theme,
    required TextEditingController controller,
    required String label,
    required String hint,
    required String suffix,
    required IconData icon,
  }) {
    return TextFormField(
      controller: controller,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: theme.primaryText),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
        prefixIcon: Icon(icon, size: 18, color: const Color(0xFF0284C7)),
        isDense: true,
        filled: true,
        fillColor: theme.surfaceTint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: theme.borderColor),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    return Dialog(
      backgroundColor: theme.cardSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Encabezado
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.monitor_heart_outlined, color: Color(0xFF0284C7), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEs ? 'Registrar Signos Vitales' : 'Record Vital Signs',
                          style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.bold, color: theme.primaryText),
                        ),
                        Text(
                          isEs
                              ? 'Ingresa los valores medidos en consulta para este paciente.'
                              : 'Enter vital values measured during this visit.',
                          style: TextStyle(fontSize: 11, color: theme.secondaryText),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 20, color: theme.secondaryText),
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              Divider(height: 24, color: theme.borderColor),

              // Campos en dos columnas
              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      theme: theme,
                      controller: _paCtrl,
                      label: isEs ? 'Presión Arterial' : 'Blood Pressure',
                      hint: '120/80',
                      suffix: 'mmHg',
                      icon: Icons.speed_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildField(
                      theme: theme,
                      controller: _fcCtrl,
                      label: isEs ? 'Frec. Cardíaca' : 'Heart Rate',
                      hint: '75',
                      suffix: isEs ? 'lpm' : 'bpm',
                      icon: Icons.favorite_border_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      theme: theme,
                      controller: _tempCtrl,
                      label: isEs ? 'Temperatura' : 'Temperature',
                      hint: '36.5',
                      suffix: '°C',
                      icon: Icons.thermostat_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildField(
                      theme: theme,
                      controller: _spo2Ctrl,
                      label: isEs ? 'Saturación SpO2' : 'SpO2 Saturation',
                      hint: '98',
                      suffix: '%',
                      icon: Icons.air_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Selector de Grupo Sanguíneo
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.surfaceTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.bloodtype_outlined, size: 18, color: Color(0xFFE11D48)),
                    const SizedBox(width: 10),
                    Text(isEs ? 'Grupo Sanguíneo:' : 'Blood Type:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: theme.primaryText)),
                    const Spacer(),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _tipoSangre,
                        dropdownColor: theme.cardSurface,
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: theme.primaryText),
                        items: _tiposSangre.map((t) => DropdownMenuItem(value: t, child: Text(t == 'Desconocido' && !isEs ? 'Unknown' : t))).toList(),
                        onChanged: (val) => setState(() => _tipoSangre = val),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Botones de Acción
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    child: Text(isEs ? 'Cancelar' : 'Cancel', style: TextStyle(color: theme.secondaryText)),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                    ),
                    onPressed: _isSaving ? null : _guardar,
                    icon: _isSaving
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      _isSaving
                          ? (isEs ? 'Guardando...' : 'Saving...')
                          : (isEs ? 'Guardar Signos' : 'Save Vitals'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
