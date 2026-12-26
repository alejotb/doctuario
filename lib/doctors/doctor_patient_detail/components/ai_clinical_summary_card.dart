import 'package:flutter/material.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';

/// Componente modular: Resumen clínico privado del médico con asistencia de IA.
class AiClinicalSummaryCard extends StatelessWidget {
  final TextEditingController controller;
  final bool generandoConIA;
  final bool guardandoResumen;
  final bool resumenModificado;
  final VoidCallback onGenerarConIA;
  final VoidCallback onGuardarResumen;

  const AiClinicalSummaryCard({
    super.key,
    required this.controller,
    required this.generandoConIA,
    required this.guardandoResumen,
    required this.resumenModificado,
    required this.onGenerarConIA,
    required this.onGuardarResumen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.primaryContainer.withValues(
                  alpha: theme.isDark ? 0.35 : 0.45),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: theme.primary.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(Icons.lock_outline_rounded,
                              size: 16, color: theme.onPrimaryContainer),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isEs
                                  ? 'Resumen clínico confidencial (Solo para ti)'
                                  : 'Confidential clinical summary (Doctor only)',
                              style: theme.labelLg
                                  .copyWith(color: theme.onPrimaryContainer),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (generandoConIA)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      TextButton.icon(
                        onPressed: onGenerarConIA,
                        icon: Icon(Icons.auto_awesome_rounded,
                            size: 15, color: theme.primary),
                        label: Text(
                          isEs ? 'Generar con IA' : 'Generate with AI',
                          style: theme.labelMd.copyWith(color: theme.primary),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  maxLines: 4,
                  style: theme.bodyMd,
                  decoration: InputDecoration(
                    hintText: isEs
                        ? 'Escribe un resumen privado sobre este paciente o pulsa "Generar con IA" para sintetizar sus consultas y estudios...'
                        : 'Write a private summary for this patient or tap "Generate with AI" to synthesize prior visits and studies...',
                    hintStyle: theme.bodySm,
                    filled: true,
                    fillColor: theme.cardSurface,
                    contentPadding: const EdgeInsets.all(12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: theme.borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: theme.borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: theme.primary, width: 1.5),
                    ),
                  ),
                ),
                if (resumenModificado) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      onPressed: guardandoResumen ? null : onGuardarResumen,
                      icon: guardandoResumen
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: theme.onPrimary),
                            )
                          : const Icon(Icons.save_outlined, size: 15),
                      label: Text(
                        isEs ? 'Guardar resumen privado' : 'Save private summary',
                        style: theme.labelMd.copyWith(color: theme.onPrimary),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primary,
                        foregroundColor: theme.onPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
