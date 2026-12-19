import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/i18n_service.dart';

/// Barra de recepción unificada para la secretaria.
/// Muestra al médico actual, la sede asignada (o selector), métricas de sala
/// y el botón para vincular un nuevo médico a la derecha.
class SecretaryDoctorSwitcherBanner extends StatelessWidget {
  const SecretaryDoctorSwitcherBanner({
    super.key,
    required this.doctoresAsignados,
    required this.doctorSeleccionadoId,
    required this.onDoctorChanged,
    required this.sedesDoctor,
    required this.sedeSeleccionadaId,
    required this.onSedeChanged,
    required this.enEsperaCount,
    required this.enConsultaCount,
    required this.pendientesCount,
    required this.onVincularDoctor,
  });

  final List<UsuariosRow> doctoresAsignados;
  final String? doctorSeleccionadoId;
  final ValueChanged<String?> onDoctorChanged;
  final List<DoctorSedesRow> sedesDoctor;
  final String? sedeSeleccionadaId;
  final ValueChanged<String?> onSedeChanged;
  final int enEsperaCount;
  final int enConsultaCount;
  final int pendientesCount;
  final VoidCallback onVincularDoctor;

  String _nombreSede(DoctorSedesRow s, bool isEs) {
    if (s.nombreSede != null && s.nombreSede!.trim().isNotEmpty) return s.nombreSede!.trim();
    if (s.numeroConsultorio != null && s.numeroConsultorio!.trim().isNotEmpty) return s.numeroConsultorio!.trim();
    if (s.ciudad != null && s.ciudad!.trim().isNotEmpty) return isEs ? 'Consultorio en ${s.ciudad}' : 'Clinic in ${s.ciudad}';
    return isEs ? 'Consultorio Principal' : 'Main Clinic';
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final accentGreen = theme.isDark ? const Color(0xFF34D399) : const Color(0xFF047857);
    final accentAmber = theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);

    final doctorActual = doctoresAsignados.firstWhere(
      (d) => d.id == doctorSeleccionadoId,
      orElse: () => doctoresAsignados.isNotEmpty ? doctoresAsignados.first : UsuariosRow({'nombre': 'Doctor'}),
    );

    final tieneMultiplesSedes = sedesDoctor.length > 1;
    final sedeActual = sedesDoctor.firstWhere(
      (s) => s.id == sedeSeleccionadaId,
      orElse: () => sedesDoctor.isNotEmpty
          ? sedesDoctor.first
          : DoctorSedesRow({'nombre_sede': isEs ? 'Consultorio Principal' : 'Main Clinic'}),
    );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: theme.isDark ? 0.18 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fila Principal: Médico actual, Sede y Botón "Vincular Médico"
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar del Doctor
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.22 : 0.12),
                backgroundImage: (doctorActual.fotoUrl != null && doctorActual.fotoUrl!.isNotEmpty)
                    ? NetworkImage(doctorActual.fotoUrl!)
                    : null,
                child: (doctorActual.fotoUrl == null || doctorActual.fotoUrl!.isEmpty)
                    ? Icon(Icons.medical_services_rounded, color: accentBlue, size: 24)
                    : null,
              ),
              const SizedBox(width: 12),

              // Información del Médico y Selector
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: theme.isDark ? 0.20 : 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.circle, color: Color(0xFF10B981), size: 7),
                              const SizedBox(width: 4),
                              Text(
                                isEs ? 'EN SERVICIO' : 'ON DUTY',
                                style: TextStyle(
                                  color: accentGreen,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    if (doctoresAsignados.length > 1)
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: doctorSeleccionadoId,
                          isDense: true,
                          dropdownColor: theme.cardSurface,
                          icon: Icon(Icons.arrow_drop_down_rounded, color: accentBlue, size: 22),
                          items: doctoresAsignados.map((d) {
                            return DropdownMenuItem<String>(
                              value: d.id,
                              child: Text(
                                '${isEs ? "Dr(a)." : "Dr."} ${(d.nombre ?? (isEs ? "Médico" : "Doctor")).trim()}',
                                style: GoogleFonts.mooli(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: theme.primaryText,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: onDoctorChanged,
                        ),
                      )
                    else
                      Text(
                        '${isEs ? "Dr(a)." : "Dr."} ${(doctorActual.nombre ?? (isEs ? "Médico" : "Doctor")).trim()}',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.mooli(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: theme.primaryText,
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Botón "Vincular Médico" ubicado a la derecha del médico
              ElevatedButton.icon(
                onPressed: onVincularDoctor,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.20 : 0.10),
                  foregroundColor: accentBlue,
                  elevation: 0,
                  side: BorderSide(color: const Color(0xFF0284C7).withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                label: Text(
                  isEs ? 'Vincular Médico' : 'Link Doctor',
                  style: GoogleFonts.mooli(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),
          Divider(height: 1, color: theme.borderColor),
          const SizedBox(height: 10),

          // Fila Secundaria: Sede asignada (o selector si tiene varias) + Contadores de Sala
          Row(
            children: [
              // Sede o Selector de Sede
              Expanded(
                child: tieneMultiplesSedes
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.surfaceTint,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: theme.borderColor),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: sedesDoctor.any((s) => s.id == sedeSeleccionadaId)
                                ? sedeSeleccionadaId
                                : (sedesDoctor.isNotEmpty ? sedesDoctor.first.id : null),
                            isDense: true,
                            isExpanded: true,
                            dropdownColor: theme.cardSurface,
                            icon: Icon(Icons.location_on_rounded, color: accentBlue, size: 16),
                            items: sedesDoctor.map((s) {
                              return DropdownMenuItem<String>(
                                value: s.id,
                                child: Text(
                                  _nombreSede(s, isEs),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.primaryText,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: onSedeChanged,
                          ),
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A).withValues(alpha: theme.isDark ? 0.18 : 0.10),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.45)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_on_rounded, color: accentGreen, size: 15),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _nombreSede(sedeActual, isEs),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: accentGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),

              const SizedBox(width: 10),

              // Contadores compactos de recepción
              _buildMetricChip(theme, isEs ? 'En Sala' : 'Waiting', '$enEsperaCount', accentGreen, const Color(0xFF059669)),
              const SizedBox(width: 6),
              _buildMetricChip(theme, isEs ? 'En Consulta' : 'In Exam', '$enConsultaCount', accentBlue, const Color(0xFF0284C7)),
              const SizedBox(width: 6),
              _buildMetricChip(theme, isEs ? 'Pendientes' : 'Pending', '$pendientesCount', accentAmber, const Color(0xFFD97706)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricChip(FlutterFlowTheme theme, String label, String value, Color textColor, Color baseColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: theme.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: baseColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: textColor.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}
