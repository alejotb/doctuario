import 'package:flutter/material.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';

/// Tarjeta de accesos directos médicos: Nueva Cita, Orden Médica, Reposo, Interconsulta.
class QuickShortcutsCard extends StatelessWidget {
  final VoidCallback onNuevaCita;
  final VoidCallback onOrdenMedica;
  final VoidCallback onReposoMedico;
  final VoidCallback onInterconsulta;

  const QuickShortcutsCard({
    super.key,
    required this.onNuevaCita,
    required this.onOrdenMedica,
    required this.onReposoMedico,
    required this.onInterconsulta,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isEs ? 'Acciones médicas frecuentes' : 'Quick clinical actions',
            style: theme.titleMd,
          ),
          const SizedBox(height: 2),
          Text(
            isEs
                ? 'Emisión ágil de órdenes, certificados e interconsultas'
                : 'Fast access to medical orders and certificates',
            style: theme.bodySm,
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 2.2,
            children: [
              _buildShortcutButton(
                theme: theme,
                icon: Icons.add_circle_outline_rounded,
                iconBg: theme.primaryContainer,
                iconFg: theme.onPrimaryContainer,
                title: isEs ? 'Nueva cita' : 'New appt',
                subtitle: isEs ? 'Cupo adicional' : 'Extra slot',
                onTap: onNuevaCita,
              ),
              _buildShortcutButton(
                theme: theme,
                icon: Icons.biotech_outlined,
                iconBg: theme.successContainer,
                iconFg: theme.onSuccessContainer,
                title: isEs ? 'Orden médica' : 'Lab order',
                subtitle: isEs ? 'Lab / Rayos X' : 'Lab / X-Ray',
                onTap: onOrdenMedica,
              ),
              _buildShortcutButton(
                theme: theme,
                icon: Icons.assignment_turned_in_outlined,
                iconBg: theme.warningContainer,
                iconFg: theme.onWarningContainer,
                title: isEs ? 'Reposo médico' : 'Medical leave',
                subtitle: isEs ? 'Incapacidad' : 'Rest note',
                onTap: onReposoMedico,
              ),
              _buildShortcutButton(
                theme: theme,
                icon: Icons.alt_route_rounded,
                iconBg: theme.secondaryContainer,
                iconFg: theme.onSecondaryContainer,
                title: isEs ? 'Interconsulta' : 'Referral',
                subtitle: isEs ? 'Especialidades' : 'Specialists',
                onTap: onInterconsulta,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildShortcutButton({
    required FlutterFlowTheme theme,
    required IconData icon,
    required Color iconBg,
    required Color iconFg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.surfaceVariant,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: iconFg, size: 16),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: theme.labelMd,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: theme.bodySm.copyWith(fontSize: 10.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
