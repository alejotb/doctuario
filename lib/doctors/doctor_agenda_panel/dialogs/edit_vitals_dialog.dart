import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';
import '../../../services/signos_vitales_service.dart';

/// Diálogo interactivo para registrar una toma horaria de signos vitales (con hora exacta,
/// medicamento administrado / observación clínica y grupo sanguíneo), conservando el
/// histórico completo de tomas para seguimiento de evolución en consultas futuras.
class EditVitalsDialog extends StatefulWidget {
  final CitasRow cita;
  final String? idPaciente;
  final String? initialPA;
  final String? initialFC;
  final String? initialTemp;
  final String? initialSpO2;
  final String? initialFR;
  final String? initialGlucemia;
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
    this.initialFR,
    this.initialGlucemia,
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
    String? initialFR,
    String? initialGlucemia,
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
        initialFR: initialFR,
        initialGlucemia: initialGlucemia,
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
  late final TextEditingController _frCtrl;
  late final TextEditingController _glucCtrl;
  late final TextEditingController _notaCtrl;
  TimeOfDay _horaToma = TimeOfDay.now();
  String? _tipoSangre;
  bool _isSaving = false;

  static const List<String> _tiposSangre = [
    'Desconocido',
    'O+',
    'O-',
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
  ];

  @override
  void initState() {
    super.initState();
    _paCtrl = TextEditingController(text: widget.initialPA ?? '');
    _fcCtrl = TextEditingController(text: widget.initialFC ?? '');
    _tempCtrl = TextEditingController(text: widget.initialTemp ?? '');
    _spo2Ctrl = TextEditingController(text: widget.initialSpO2 ?? '');
    _frCtrl = TextEditingController(text: widget.initialFR ?? '');
    _glucCtrl = TextEditingController(text: widget.initialGlucemia ?? '');
    _notaCtrl = TextEditingController();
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
    _frCtrl.dispose();
    _glucCtrl.dispose();
    _notaCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final isEs = context.isEs;
    setState(() => _isSaving = true);
    try {
      final docClient = DualDatabaseConfig.instance.doctorClient;
      final now = DateTime.now();
      final fechaRegistro = DateTime(
        now.year,
        now.month,
        now.day,
        _horaToma.hour,
        _horaToma.minute,
      );

      final pacId = widget.idPaciente ?? widget.cita.idPaciente ?? '';
      final docId = widget.cita.idDoctor ??
          SupaFlow.client.auth.currentUser?.id ??
          '';

      // 1. Registrar nueva toma horaria (anexa a signos_vitales_registro y actualiza snapshot de citas)
      await SignosVitalesService.instance.registrarToma(
        idPaciente: pacId,
        idDoctor: docId,
        idCita: widget.cita.id,
        fechaRegistro: fechaRegistro,
        pa: _paCtrl.text.trim(),
        fc: _fcCtrl.text.trim(),
        fr: _frCtrl.text.trim(),
        temp: _tempCtrl.text.trim(),
        spo2: _spo2Ctrl.text.trim(),
        glucemia: _glucCtrl.text.trim(),
        medicamentoONota: _notaCtrl.text.trim(),
      );

      // 2. Guardar grupo sanguíneo en el paciente si corresponde
      final sangVal = _tipoSangre == 'Desconocido' ? null : _tipoSangre;
      if (pacId.isNotEmpty) {
        try {
          await docClient.from('pacientes').update({
            'tipo_sangre': sangVal,
          }).eq('id', pacId);
        } catch (_) {}

        try {
          await docClient.from('usuarios').update({
            'tipo_sangre': sangVal,
          }).eq('id', pacId);
        } catch (_) {}
      }

      widget.onVitalsActualizados();

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs
                ? 'Toma horaria de signos vitales registrada correctamente.'
                : 'Hourly vital signs reading saved.'),
            backgroundColor: FlutterFlowTheme.of(context).success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '${isEs ? "Error al guardar signos" : "Error saving vitals"}: $e'),
            backgroundColor: FlutterFlowTheme.of(context).error,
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
      style: TextStyle(
          fontSize: 13, fontWeight: FontWeight.bold, color: theme.primaryText),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
        prefixIcon: Icon(icon, size: 18, color: theme.primary),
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
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.monitor_heart_outlined,
                        color: theme.onPrimaryContainer, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEs
                              ? 'Registrar toma horaria de vitales'
                              : 'Log hourly vital signs',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: theme.primaryText),
                        ),
                        Text(
                          isEs
                              ? 'Cada toma queda con su hora exacta para seguir la evolución del paciente.'
                              : 'Each reading is timestamped to track clinical stabilization.',
                          style: TextStyle(
                              fontSize: 11.5, color: theme.secondaryText),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close,
                        size: 20, color: theme.secondaryText),
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              Divider(height: 22, color: theme.borderColor),

              // Selector de hora exacta
              InkWell(
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _horaToma,
                  );
                  if (picked != null) setState(() => _horaToma = picked);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.surfaceTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.access_time_rounded,
                          size: 18, color: theme.primary),
                      const SizedBox(width: 8),
                      Text(
                        '${isEs ? "Hora de la toma" : "Reading time"}: ${_horaToma.format(context)}',
                        style: theme.labelLg,
                      ),
                      const Spacer(),
                      Text(
                        isEs ? 'Cambiar' : 'Change',
                        style: theme.labelSm.copyWith(color: theme.primary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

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
                      label: isEs ? 'Saturación SpO₂' : 'SpO₂ Saturation',
                      hint: '98',
                      suffix: '%',
                      icon: Icons.air_rounded,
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
                      controller: _frCtrl,
                      label: isEs ? 'Frec. Resp.' : 'Resp. Rate',
                      hint: '16',
                      suffix: 'rpm',
                      icon: Icons.wind_power_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildField(
                      theme: theme,
                      controller: _glucCtrl,
                      label: isEs ? 'Glucemia' : 'Glucose',
                      hint: '105',
                      suffix: 'mg/dL',
                      icon: Icons.water_drop_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _notaCtrl,
                maxLines: 2,
                style: theme.bodyMd,
                decoration: InputDecoration(
                  labelText: isEs
                      ? 'Medicamento administrado / Nota de evolución'
                      : 'Medication given / Evolution note',
                  hintText: isEs
                      ? 'Ej: Control 1h post antihipertensivo / Paciente compensado'
                      : 'E.g., 1h post antihypertensive / Patient stabilized',
                  prefixIcon: Icon(Icons.medication_liquid_outlined,
                      size: 18, color: theme.primary),
                  isDense: true,
                  filled: true,
                  fillColor: theme.surfaceTint,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: theme.borderColor),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Selector de Grupo Sanguíneo
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.surfaceTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bloodtype_outlined,
                        size: 18, color: theme.error),
                    const SizedBox(width: 10),
                    Text(
                      isEs ? 'Grupo Sanguíneo:' : 'Blood Type:',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.primaryText),
                    ),
                    const Spacer(),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _tipoSangre,
                        dropdownColor: theme.cardSurface,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: theme.primaryText),
                        items: _tiposSangre
                            .map((t) => DropdownMenuItem(
                                value: t,
                                child: Text(t == 'Desconocido' && !isEs
                                    ? 'Unknown'
                                    : t)))
                            .toList(),
                        onChanged: (val) => setState(() => _tipoSangre = val),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    child: Text(isEs ? 'Cancelar' : 'Cancel',
                        style: TextStyle(color: theme.secondaryText)),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 11),
                    ),
                    onPressed: _isSaving ? null : _guardar,
                    icon: _isSaving
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: theme.onPrimary))
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      _isSaving
                          ? (isEs ? 'Guardando...' : 'Saving...')
                          : (isEs ? 'Registrar toma' : 'Save reading'),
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
