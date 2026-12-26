import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '/doctors/components/doctor_logo_config_dialog.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/i18n_service.dart';
import '../components/doctor_setup_ui_helpers.dart';

class DoctorCapacityPreferencesStep extends StatelessWidget {
  const DoctorCapacityPreferencesStep({
    super.key,
    required this.pacientesPorDia,
    required this.onPacientesPorDiaChanged,
    required this.aceptaTelemedicina,
    required this.onAceptaTelemedicinaChanged,
    required this.aceptaEmergencias,
    required this.onAceptaEmergenciasChanged,
    required this.logoUrl,
    required this.idDoctor,
    required this.onLogoUpdated,
  });

  final int pacientesPorDia;
  final ValueChanged<int> onPacientesPorDiaChanged;
  final bool aceptaTelemedicina;
  final ValueChanged<bool> onAceptaTelemedicinaChanged;
  final bool aceptaEmergencias;
  final ValueChanged<bool> onAceptaEmergenciasChanged;
  final String? logoUrl;
  final String idDoctor;
  final ValueChanged<String?> onLogoUpdated;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final amberFg = theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E);
    final amberSub = theme.isDark ? const Color(0xFFFDE68A) : const Color(0xFFB45309);
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final accentGreen = theme.isDark ? const Color(0xFF34D399) : const Color(0xFF059669);

    return Column(
      children: [
        // Paso 3: Capacidad de Pacientes Diarios
        DoctorSetupCardWrapper(
          icon: Icons.people_outline_rounded,
          iconColor: const Color(0xFFD97706),
          title: isEs ? '3. Límite de Pacientes por Jornada' : '3. Daily Patient Limit',
          subtitle: isEs
              ? 'Define cuántos pacientes deseas agendar como máximo en cada turno de consulta.'
              : 'Define the maximum number of patients you wish to schedule per consultation shift.',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFD97706).withValues(alpha: theme.isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEs ? 'Pacientes por Día' : 'Patients per Day',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: amberFg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isEs
                            ? 'Evita sobrecupos bloqueando citas automáticamente al llegar al límite.'
                            : 'Prevents overbooking by automatically blocking slots when the limit is reached.',
                        style: TextStyle(fontSize: 11.5, color: amberSub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton.filledTonal(
                      icon: const Icon(Icons.remove, size: 18),
                      style: IconButton.styleFrom(
                        backgroundColor: theme.cardSurface,
                        foregroundColor: amberFg,
                      ),
                      onPressed: pacientesPorDia > 1
                          ? () => onPacientesPorDiaChanged(pacientesPorDia - 1)
                          : null,
                    ),
                    Container(
                      constraints: const BoxConstraints(minWidth: 44),
                      alignment: Alignment.center,
                      child: Text(
                        '$pacientesPorDia',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: amberFg,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      icon: const Icon(Icons.add, size: 18),
                      style: IconButton.styleFrom(
                        backgroundColor: theme.cardSurface,
                        foregroundColor: amberFg,
                      ),
                      onPressed: () => onPacientesPorDiaChanged(pacientesPorDia + 1),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Paso 4: Preferencias adicionales
        DoctorSetupCardWrapper(
          icon: Icons.tune_rounded,
          iconColor: const Color(0xFF8B5CF6),
          title: isEs ? '4. Preferencias de Atención Iniciales' : '4. Initial Practice Preferences',
          subtitle: isEs
              ? 'Configuraciones adicionales para tu práctica médica (podrás editar más adelante).'
              : 'Additional settings for your medical practice (editable anytime).',
          child: Column(
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isEs ? 'Aceptar Consultas Virtuales / Telemedicina' : 'Accept Virtual Visits / Telemedicine',
                  style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.bold, color: theme.primaryText),
                ),
                subtitle: Text(
                  isEs
                      ? 'Permitir que los pacientes agenden videoconsultas en tu disponibilidad.'
                      : 'Allow patients to book video consultations in your availability.',
                  style: TextStyle(fontSize: 11.5, color: theme.secondaryText),
                ),
                value: aceptaTelemedicina,
                activeTrackColor: const Color(0xFF0284C7),
                onChanged: onAceptaTelemedicinaChanged,
              ),
              Divider(color: theme.borderColor),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isEs ? 'Aceptar Pacientes de Emergencia / Sin Cita' : 'Accept Emergency / Walk-in Patients',
                  style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.bold, color: theme.primaryText),
                ),
                subtitle: Text(
                  isEs
                      ? 'Permite agregar cupos de emergencia directamente desde tu panel de agenda.'
                      : 'Allows adding emergency slots directly from your schedule panel.',
                  style: TextStyle(fontSize: 11.5, color: theme.secondaryText),
                ),
                value: aceptaEmergencias,
                activeTrackColor: const Color(0xFF0284C7),
                onChanged: onAceptaEmergenciasChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Paso 5: Membrete o Logotipo Médico
        DoctorSetupCardWrapper(
          icon: Icons.business_rounded,
          iconColor: const Color(0xFF0284C7),
          title: isEs ? '5. Membrete o Logotipo Institucional (Opcional)' : '5. Letterhead or Institutional Logo (Optional)',
          subtitle: isEs
              ? 'Logotipo de tu clínica o consultorio privado que se incluirá en tus informes y recetas médicas.'
              : 'Your clinic or private office logo to include on printed medical reports and prescriptions.',
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: theme.surfaceTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: logoUrl != null && logoUrl!.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.network(
                              logoUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.local_hospital_rounded,
                                color: accentBlue,
                                size: 32,
                              ),
                            ),
                          )
                        : Icon(
                            Icons.local_hospital_rounded,
                            color: accentBlue,
                            size: 32,
                          ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          logoUrl != null && logoUrl!.isNotEmpty
                              ? (isEs ? 'Logotipo configurado' : 'Logo configured')
                              : (isEs ? 'Sin logotipo configurado' : 'No logo configured'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: logoUrl != null && logoUrl!.isNotEmpty
                                ? accentGreen
                                : theme.primaryText,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isEs
                              ? 'Aparecerá en el encabezado de las historias clínicas impresas.'
                              : 'Will appear in the header of printed clinical records.',
                          style: TextStyle(fontSize: 11.5, color: theme.secondaryText),
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          onPressed: () async {
                            final nuevoLogo = await DoctorLogoConfigDialog.show(
                              context,
                              idDoctor: idDoctor,
                              initialLogoUrl: logoUrl,
                              onLogoUpdated: onLogoUpdated,
                            );
                            if (nuevoLogo != null) {
                              onLogoUpdated(nuevoLogo);
                            }
                          },
                          icon: const Icon(Icons.add_photo_alternate_rounded, size: 16),
                          label: Text(
                            logoUrl != null && logoUrl!.isNotEmpty
                                ? (isEs ? 'Gestionar Logotipo' : 'Manage Logo')
                                : (isEs ? 'Subir Logotipo' : 'Upload Logo'),
                            style: const TextStyle(fontSize: 12),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
