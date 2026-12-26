import 'package:flutter/material.dart';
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
    final isWide = MediaQuery.of(context).size.width >= 760;

    final doctorActual = doctoresAsignados.firstWhere(
      (d) => d.id == doctorSeleccionadoId,
      orElse: () => doctoresAsignados.isNotEmpty
          ? doctoresAsignados.first
          : UsuariosRow({'nombre': 'Doctor'}),
    );

    final tieneMultiplesSedes = sedesDoctor.length > 1;
    final sedeActual = sedesDoctor.firstWhere(
      (s) => s.id == sedeSeleccionadaId,
      orElse: () => sedesDoctor.isNotEmpty
          ? sedesDoctor.first
          : DoctorSedesRow({
              'nombre_sede': isEs ? 'Consultorio Principal' : 'Main Clinic',
            }),
    );

    final doctorDisplayName =
        '${isEs ? "Dr(a)." : "Dr."} ${(doctorActual.nombre ?? (isEs ? "Médico" : "Doctor")).trim()}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Banner destacado Stitch: Médico en pantalla
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isWide ? 16 : 14),
          decoration: BoxDecoration(
            color: theme.primaryContainer.withValues(alpha: theme.isDark ? 0.35 : 0.45),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.primary.withValues(alpha: 0.30)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 14,
            runSpacing: 12,
            children: [
              // Identidad del médico activo
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: isWide ? 52 : 44,
                    height: isWide ? 52 : 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.cardSurface,
                      border: Border.all(color: theme.outlineStrong),
                    ),
                    child: ClipOval(
                      child: (doctorActual.fotoUrl != null &&
                              doctorActual.fotoUrl!.trim().isNotEmpty)
                          ? Image.network(
                              doctorActual.fotoUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.medical_services_outlined,
                                color: theme.primary,
                                size: 22,
                              ),
                            )
                          : Icon(
                              Icons.medical_services_outlined,
                              color: theme.primary,
                              size: 22,
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: isWide ? 360 : 210),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.medical_information_outlined,
                                size: 14, color: theme.primary),
                            const SizedBox(width: 5),
                            Text(
                              isEs ? 'Médico en pantalla' : 'Active specialist',
                              style: theme.labelSm.copyWith(color: theme.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          doctorDisplayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.headlineMd.copyWith(
                            fontSize: isWide ? 18 : 16,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.apartment_outlined,
                                size: 14, color: theme.secondaryText),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _nombreSede(sedeActual, isEs),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.bodySm.copyWith(color: theme.secondaryText),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Controles de cambio de médico, sede y vinculación
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (doctoresAsignados.length > 1)
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: theme.cardSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.outlineStrong),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: doctorSeleccionadoId,
                          dropdownColor: theme.cardSurface,
                          icon: Icon(Icons.keyboard_arrow_down_rounded,
                              color: theme.secondaryText, size: 20),
                          items: doctoresAsignados.map((d) {
                            return DropdownMenuItem<String>(
                              value: d.id,
                              child: Text(
                                '${isEs ? "Dr(a)." : "Dr."} ${(d.nombre ?? (isEs ? "Médico" : "Doctor")).trim()}',
                                style: theme.labelLg,
                              ),
                            );
                          }).toList(),
                          onChanged: onDoctorChanged,
                        ),
                      ),
                    ),
                  if (tieneMultiplesSedes)
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: theme.cardSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.borderColor),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: sedesDoctor.any((s) => s.id == sedeSeleccionadaId)
                              ? sedeSeleccionadaId
                              : (sedesDoctor.isNotEmpty ? sedesDoctor.first.id : null),
                          dropdownColor: theme.cardSurface,
                          icon: Icon(Icons.location_on_outlined,
                              color: theme.primary, size: 17),
                          items: sedesDoctor.map((s) {
                            return DropdownMenuItem<String>(
                              value: s.id,
                              child: Text(
                                _nombreSede(s, isEs),
                                overflow: TextOverflow.ellipsis,
                                style: theme.labelMd,
                              ),
                            );
                          }).toList(),
                          onChanged: onSedeChanged,
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: onVincularDoctor,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.cardSurface,
                      foregroundColor: theme.primary,
                      side: BorderSide(color: theme.borderColor),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      minimumSize: const Size(0, 40),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_outlined, size: 17),
                    label: Text(
                      isEs ? 'Vincular médico' : 'Link doctor',
                      style: theme.labelMd.copyWith(color: theme.primary),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Tira compacta de 3 KPIs operativos (Stitch flat cards)
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                theme,
                label: isEs ? 'En sala de espera' : 'Waiting room',
                value: '$enEsperaCount',
                valueColor: theme.secondary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKpiCard(
                theme,
                label: isEs ? 'En consulta ahora' : 'In consultation',
                value: '$enConsultaCount',
                valueColor: theme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKpiCard(
                theme,
                label: isEs ? 'Pendientes / Confirmadas' : 'Pending / Confirmed',
                value: '$pendientesCount',
                valueColor: pendientesCount > 0 ? theme.warning : theme.primaryText,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiCard(
    FlutterFlowTheme theme, {
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.labelSm.copyWith(color: theme.secondaryText),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.metricLg.copyWith(
              fontSize: 20,
              height: 1.2,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
