import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';

/// Sección para seleccionar la Sede de atención y la Fecha/Hora de la cita
/// con soporte para detección inteligente de la sede según los días y horario del doctor.
class AppointmentVenueDatetimeSection extends StatelessWidget {
  final List<DoctorSedesRow> sedes;
  final String? idSedeSeleccionada;
  final String? sedeDetectadaAuto;
  final DateTime fechaCita;
  final String horaSeleccionadaStr;
  final bool esEmergencia;
  final bool esOrdenLlegada;
  final List<String> horasDisponibles;
  final ValueChanged<String?> onSedeChanged;
  final ValueChanged<DateTime> onFechaChanged;
  final ValueChanged<String> onHoraChanged;
  final VoidCallback onCrearSedeRapida;
  final VoidCallback? onIrAConfigurarSedes;

  const AppointmentVenueDatetimeSection({
    super.key,
    required this.sedes,
    required this.idSedeSeleccionada,
    required this.sedeDetectadaAuto,
    required this.fechaCita,
    required this.horaSeleccionadaStr,
    required this.esEmergencia,
    this.esOrdenLlegada = false,
    required this.horasDisponibles,
    required this.onSedeChanged,
    required this.onFechaChanged,
    required this.onHoraChanged,
    required this.onCrearSedeRapida,
    this.onIrAConfigurarSedes,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final locale = context.dateLocale;
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final suggestedBlue = theme.isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
    final amberFg = theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E);
    final tealFg = theme.isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Encabezado de Sede
        Row(
          children: [
            Expanded(
              child: Text(
                isEs ? '2. Sede de Atención:' : '2. Clinic Location:',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: theme.primaryText,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (sedeDetectadaAuto != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: theme.isDark ? 0.20 : 0.10),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF2563EB).withValues(alpha: 0.45)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 12,
                      color: suggestedBlue,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isEs ? 'Sugerida' : 'Suggested',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: suggestedBlue,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),

        // Selector de Sedes o botón de creación si está vacío
        if (sedes.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            key: ValueKey(idSedeSeleccionada),
            isExpanded: true,
            dropdownColor: theme.cardSurface,
            style: TextStyle(fontSize: 12.5, color: theme.primaryText),
            initialValue: sedes.any((s) => s.id == idSedeSeleccionada)
                ? idSedeSeleccionada
                : (sedes.isNotEmpty ? sedes.first.id : null),
            decoration: InputDecoration(
              labelText: isEs ? 'Consultorio / Sede Médica' : 'Office / Medical Clinic',
              isDense: true,
              border: const OutlineInputBorder(),
              prefixIcon: Icon(
                Icons.location_on_rounded,
                size: 18,
                color: accentBlue,
              ),
            ),
            selectedItemBuilder: (context) {
              return sedes.map((s) {
                final ciudad = (s.ciudad?.isNotEmpty == true) ? ' (${s.ciudad})' : '';
                return Text(
                  '${s.nombreSede ?? (isEs ? "Consultorio" : "Clinic")}$ciudad',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(fontSize: 12.5, color: theme.primaryText),
                );
              }).toList();
            },
            items: sedes.map((s) {
              final ciudad = (s.ciudad?.isNotEmpty == true) ? ' (${s.ciudad})' : '';
              final dias = s.diasAtencion?.isNotEmpty == true
                  ? ' • ${s.diasAtencion}'
                  : '';
              return DropdownMenuItem(
                value: s.id,
                child: Text(
                  '${s.nombreSede ?? (isEs ? "Consultorio" : "Clinic")}$ciudad$dias',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(fontSize: 12, color: theme.primaryText),
                ),
              );
            }).toList(),
            onChanged: onSedeChanged,
          ),
          if (sedeDetectadaAuto != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Text(
                isEs
                    ? 'Detectada automáticamente según tu horario de los ${DateFormat("EEEE", locale).format(fechaCita)}.'
                    : 'Auto-detected based on your ${DateFormat("EEEE", locale).format(fechaCita)} schedule.',
                style: TextStyle(
                  fontSize: 11,
                  color: suggestedBlue,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
        ] else
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFD97706).withValues(alpha: theme.isDark ? 0.16 : 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: amberFg,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isEs
                            ? 'No tienes sedes vinculadas para este horario.'
                            : 'No clinics linked for this schedule.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: amberFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onIrAConfigurarSedes != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: accentBlue,
                            side: BorderSide(color: accentBlue),
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          icon: const Icon(Icons.settings_suggest_rounded, size: 14),
                          label: Text(
                            isEs ? 'Configurar Sedes' : 'Configure Clinics',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onPressed: onIrAConfigurarSedes,
                        ),
                      ),
                    if (onIrAConfigurarSedes != null) const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(Icons.add_location_alt_rounded, size: 14),
                        label: Text(
                          isEs ? 'Crear Principal' : 'Create Main',
                          style: const TextStyle(fontSize: 11),
                        ),
                        onPressed: onCrearSedeRapida,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

        const SizedBox(height: 14),

        // 2. Selector de Fecha y Hora (si no es urgencia inmediata)
        if (!esEmergencia) ...[
          Text(
            isEs ? '3. Fecha y Hora de la Cita:' : '3. Appointment Date & Time:',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: theme.primaryText,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: InkWell(
                  onTap: () async {
                    final now = DateTime.now();
                    final hoy = DateTime(now.year, now.month, now.day);
                    final picked = await showDatePicker(
                      context: context,
                      initialDate:
                          fechaCita.isBefore(hoy) ? hoy : fechaCita,
                      firstDate: hoy,
                      lastDate: hoy.add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      onFechaChanged(picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.borderColor),
                      borderRadius: BorderRadius.circular(8),
                      color: theme.surfaceTint,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 16,
                          color: accentBlue,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            DateFormat(isEs ? "EEE, d 'de' MMM" : "EEE, MMM d", locale)
                                .format(fechaCita),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.primaryText,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (esOrdenLlegada)
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: theme.isDark ? 0.18 : 0.10),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.groups_rounded, size: 16, color: tealFg),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            isEs ? 'Por orden de llegada' : 'Walk-in order',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: tealFg,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(horaSeleccionadaStr),
                    isExpanded: true,
                    dropdownColor: theme.cardSurface,
                    style: TextStyle(fontSize: 11.5, color: theme.primaryText),
                    initialValue: horaSeleccionadaStr,
                    decoration: InputDecoration(
                      labelText: isEs ? 'Hora' : 'Time',
                      isDense: true,
                      border: const OutlineInputBorder(),
                      prefixIcon: Icon(
                        Icons.access_time_rounded,
                        size: 16,
                        color: accentBlue,
                      ),
                    ),
                    items: horasDisponibles
                        .map((h) => DropdownMenuItem(
                              value: h,
                              child: Text(
                                h,
                                style: TextStyle(fontSize: 11.5, color: theme.primaryText),
                              ),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) onHoraChanged(val);
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}
