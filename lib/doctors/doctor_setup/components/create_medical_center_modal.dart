import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/i18n_service.dart';
import '/services/medical_centers_service.dart';

class CreateMedicalCenterModal {
  CreateMedicalCenterModal._();

  static Future<CentroMedicoItem?> show(
    BuildContext context, {
    required String ciudad,
    required String estado,
    required String idDoctor,
  }) async {
    final nombreCtrl = TextEditingController();
    final dirCtrl = TextEditingController();
    final telCtrl = TextEditingController();
    String tipoInst = 'Clinica';
    bool guardandoCentro = false;
    CentroMedicoItem? centroCreado;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final theme = FlutterFlowTheme.of(ctx);
          final isEs = ctx.isEs;
          final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
          return AlertDialog(
            backgroundColor: theme.cardSurface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.local_hospital_rounded,
                    color: accentBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isEs ? 'Agregar Nueva Institución Médica' : 'Add New Medical Facility',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.primaryText,
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEs
                        ? 'Se guardará para $ciudad, $estado y estará disponible para todos los médicos.'
                        : 'It will be saved for $ciudad, $estado and made available to all doctors.',
                    style: TextStyle(fontSize: 12, color: theme.secondaryText),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nombreCtrl,
                    style: TextStyle(color: theme.primaryText),
                    decoration: InputDecoration(
                      labelText: isEs ? 'Nombre de la Clínica u Hospital *' : 'Clinic or Hospital Name *',
                      hintText: isEs ? 'Ej. Clínica San Pedro' : 'E.g. St. Peter Clinic',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: tipoInst,
                    dropdownColor: theme.cardSurface,
                    style: TextStyle(color: theme.primaryText),
                    decoration: InputDecoration(
                      labelText: isEs ? 'Tipo de Institución' : 'Facility Type',
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem(value: 'Clinica', child: Text(isEs ? 'Clínica Privada' : 'Private Clinic', style: TextStyle(color: theme.primaryText))),
                      DropdownMenuItem(value: 'Hospital', child: Text(isEs ? 'Hospital Público' : 'Public Hospital', style: TextStyle(color: theme.primaryText))),
                      DropdownMenuItem(value: 'Centro Medico', child: Text(isEs ? 'Centro Médico / Ambulatorio' : 'Medical Center / Outpatient', style: TextStyle(color: theme.primaryText))),
                      DropdownMenuItem(value: 'Policlinica', child: Text(isEs ? 'Policlínica' : 'Polyclinic', style: TextStyle(color: theme.primaryText))),
                    ],
                    onChanged: (v) => setModalState(() => tipoInst = v ?? 'Clinica'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: dirCtrl,
                    style: TextStyle(color: theme.primaryText),
                    decoration: InputDecoration(
                      labelText: isEs ? 'Dirección o Referencia' : 'Address or Landmark',
                      hintText: isEs ? 'Ej. Av. Principal, Sector Centro' : 'E.g. Main Ave, Downtown',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: telCtrl,
                    keyboardType: TextInputType.phone,
                    style: TextStyle(color: theme.primaryText),
                    decoration: InputDecoration(
                      labelText: isEs ? 'Teléfono de Contacto (Opcional)' : 'Contact Phone (Optional)',
                      hintText: isEs ? 'Ej. 0271-2250000' : 'E.g. 0271-2250000',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text(isEs ? 'Cancelar' : 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: guardandoCentro
                    ? null
                    : () async {
                        final nombre = nombreCtrl.text.trim();
                        if (nombre.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(isEs ? 'Ingresa el nombre del centro médico' : 'Enter the medical center name')),
                          );
                          return;
                        }

                        setModalState(() => guardandoCentro = true);
                        final nuevoCentro = await MedicalCentersService.registrarNuevoCentro(
                          nombre: nombre,
                          tipo: tipoInst,
                          ciudad: ciudad,
                          estado: estado,
                          direccion: dirCtrl.text.trim(),
                          telefono: telCtrl.text.trim(),
                          registradoPorDoctorId: idDoctor,
                        );

                        if (dialogCtx.mounted) {
                          Navigator.pop(dialogCtx);
                        }

                        if (nuevoCentro != null && context.mounted) {
                          centroCreado = nuevoCentro;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isEs ? '✅ Centro "${nuevoCentro.nombre}" añadido con éxito.' : '✅ Facility "${nuevoCentro.nombre}" added.'),
                              backgroundColor: Colors.teal,
                            ),
                          );
                        }
                      },
                child: guardandoCentro
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : Text(isEs ? 'Guardar Institución' : 'Save Facility'),
              ),
            ],
          );
        },
      ),
    );

    return centroCreado;
  }
}
