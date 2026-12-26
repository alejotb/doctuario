import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';
import '../../../services/medical_exam_service.dart';
import '../../components/medical_exam_viewer_dialog.dart';

/// Diálogo para revisar, dictaminar y validar con firma médica un estudio de laboratorio o imagen.
class ReviewLabExamDialog extends StatefulWidget {
  final ExamenesMedicosRow examen;
  final UsuariosRow? paciente;
  final VoidCallback onExamenRevisado;

  const ReviewLabExamDialog({
    super.key,
    required this.examen,
    required this.paciente,
    required this.onExamenRevisado,
  });

  static Future<void> show(
    BuildContext context, {
    required ExamenesMedicosRow examen,
    required UsuariosRow? paciente,
    required VoidCallback onExamenRevisado,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => ReviewLabExamDialog(
        examen: examen,
        paciente: paciente,
        onExamenRevisado: onExamenRevisado,
      ),
    );
  }

  @override
  State<ReviewLabExamDialog> createState() => _ReviewLabExamDialogState();
}

class _ReviewLabExamDialogState extends State<ReviewLabExamDialog> {
  late TextEditingController _hallazgosCtrl;
  late TextEditingController _correoFamiliarCtrl;
  late DateTime _fechaEntrega;
  late bool _compartirConPaciente;
  bool _isSaving = false;
  String? _secureImageUrl;

  @override
  void initState() {
    super.initState();
    _hallazgosCtrl = TextEditingController(
      text: widget.examen.hallazgos ?? widget.examen.notas ?? '',
    );
    _correoFamiliarCtrl = TextEditingController(
      text: widget.examen.getField<String>('correo_familiar') ?? '',
    );
    _compartirConPaciente =
        widget.examen.getField<bool>('compartir_con_paciente') ?? true;
    _fechaEntrega = widget.examen.fechaEntrega ?? DateTime.now();
    if (widget.examen.archivoUrl != null &&
        widget.examen.archivoUrl!.isNotEmpty) {
      MedicalExamService.getSecureExamUrl(widget.examen.archivoUrl!).then((url) {
        if (mounted) setState(() => _secureImageUrl = url);
      });
    }
  }

  @override
  void dispose() {
    _hallazgosCtrl.dispose();
    _correoFamiliarCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardarYFirmar() async {
    final isEs = context.isEs;
    setState(() => _isSaving = true);
    try {
      await MedicalExamService().guardarHallazgosYRevisar(
        idExamen: widget.examen.id,
        hallazgos: _hallazgosCtrl.text.trim(),
        fechaEntrega: _fechaEntrega,
        compartirConPaciente: _compartirConPaciente,
        correoFamiliar: _correoFamiliarCtrl.text.trim(),
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs
                ? '✅ Estudio revisado y firmado correctamente.'
                : '✅ Study reviewed and signed.'),
            backgroundColor: Colors.teal,
          ),
        );
        widget.onExamenRevisado();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '${isEs ? "Error al revisar estudio" : "Error reviewing study"}: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    return AlertDialog(
      backgroundColor: theme.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.borderColor),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: theme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.biotech_rounded,
                color: theme.onErrorContainer, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.examen.titulo ??
                  (isEs ? 'Revisión de Estudio Médico' : 'Medical Study Review'),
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
              '${isEs ? "Paciente" : "Patient"}: ${widget.paciente?.nombre ?? (isEs ? "Paciente" : "Patient")}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
                color: theme.primaryText,
              ),
            ),
            if (widget.examen.tipoExamen != null)
              Text(
                '${isEs ? "Tipo" : "Type"}: ${widget.examen.tipoExamen}',
                style: TextStyle(color: theme.secondaryText, fontSize: 12),
              ),
            if (widget.examen.fechaEstudio != null)
              Text(
                '${isEs ? "Fecha de estudio" : "Study date"}: ${DateFormat('dd/MM/yyyy').format(widget.examen.fechaEstudio!)}',
                style: TextStyle(color: theme.secondaryText, fontSize: 12),
              ),
            const SizedBox(height: 12),
            if (widget.examen.archivoUrl != null &&
                widget.examen.archivoUrl!.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  _secureImageUrl ?? widget.examen.archivoUrl!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 92,
                    decoration: BoxDecoration(
                      color: theme.surfaceVariant,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Center(
                      child: Text(
                        isEs
                            ? 'Documento adjunto (PDF / Imagen médica)'
                            : 'Attached document (PDF / Medical image)',
                        style:
                            TextStyle(fontSize: 12, color: theme.secondaryText),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.open_in_full_rounded, size: 16),
                  label: Text(
                    isEs
                        ? 'Abrir visor / Imprimir estudio original'
                        : 'Open viewer / Print raw study',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.primary,
                    side: BorderSide(color: theme.borderColor),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    MedicalExamViewerDialog.show(
                      context,
                      examen: widget.examen,
                      paciente: widget.paciente,
                      onActualizado: widget.onExamenRevisado,
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _hallazgosCtrl,
              maxLines: 3,
              style: TextStyle(color: theme.primaryText, fontSize: 13.5),
              decoration: InputDecoration(
                labelText: isEs
                    ? 'Hallazgos Clínicos / Notas Internas (no se imprimen en el estudio)'
                    : 'Clinical Findings / Internal Notes (not printed on raw study)',
                hintText: isEs
                    ? 'Ingresa los hallazgos médicos observados...'
                    : 'Enter observed clinical findings...',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _fechaEntrega,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) {
                  setState(() => _fechaEntrega = picked);
                }
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  border: Border.all(color: theme.borderColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${isEs ? "Fecha de entrega" : "Delivery date"}: ${DateFormat('dd/MM/yyyy').format(_fechaEntrega)}',
                      style: TextStyle(fontSize: 12, color: theme.primaryText),
                    ),
                    Icon(Icons.calendar_today,
                        size: 16, color: theme.secondaryText),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: theme.surfaceVariant.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          isEs
                              ? '¿Compartir con el paciente?'
                              : 'Share with patient?',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: theme.primaryText,
                          ),
                        ),
                      ),
                      Switch(
                        value: _compartirConPaciente,
                        activeThumbColor: theme.primary,
                        onChanged: (val) {
                          setState(() => _compartirConPaciente = val);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isEs
                        ? 'Si el paciente es un adulto mayor o menor sin correo, asocia la cuenta del familiar responsable:'
                        : 'If the patient is a senior or minor without email, link a guardian email:',
                    style: TextStyle(fontSize: 11, color: theme.secondaryText),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _correoFamiliarCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(color: theme.primaryText, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: isEs
                          ? 'Correo del familiar / tutor responsable'
                          : 'Guardian / family email',
                      hintText: 'familiar@correo.com',
                      prefixIcon: const Icon(Icons.family_restroom, size: 20),
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isEs ? 'Cerrar' : 'Close',
              style: TextStyle(color: theme.secondaryText)),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.primary,
            foregroundColor: theme.onPrimary,
          ),
          icon: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check, size: 16),
          label: Text(isEs ? 'Firmar y Validar' : 'Sign & Validate'),
          onPressed: _isSaving ? null : _guardarYFirmar,
        ),
      ],
    );
  }
}
