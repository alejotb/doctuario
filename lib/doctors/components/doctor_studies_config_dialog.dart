import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/doctor_studies_service.dart';
import '../../services/i18n_service.dart';

/// Diálogo interactivo para que los doctores configuren qué estudios o procedimientos
/// realizan en su consultorio y asignen el tiempo adicional que cada uno suma a la consulta.
class DoctorStudiesConfigDialog extends StatefulWidget {
  final String idDoctor;
  final VoidCallback? onActualizado;

  const DoctorStudiesConfigDialog({
    super.key,
    required this.idDoctor,
    this.onActualizado,
  });

  static Future<void> show(
    BuildContext context, {
    required String idDoctor,
    VoidCallback? onActualizado,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => DoctorStudiesConfigDialog(
        idDoctor: idDoctor,
        onActualizado: onActualizado,
      ),
    );
  }

  @override
  State<DoctorStudiesConfigDialog> createState() =>
      _DoctorStudiesConfigDialogState();
}

class _DoctorStudiesConfigDialogState extends State<DoctorStudiesConfigDialog> {
  List<DoctorEstudioConfig> _estudios = [];
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _cargarConfiguracion();
  }

  Future<void> _cargarConfiguracion() async {
    setState(() => _isLoading = true);
    final lista = await DoctorStudiesService.instance
        .obtenerEstudiosConfigurados(widget.idDoctor);
    if (mounted) {
      setState(() {
        _estudios = lista;
        _isLoading = false;
      });
    }
  }

  Future<void> _guardarCambios() async {
    final isEs = I18nService.instance.isSpanish;
    setState(() => _isSaving = true);
    final ok = await DoctorStudiesService.instance.guardarEstudiosDoctor(
      idDoctor: widget.idDoctor,
      estudios: _estudios,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      if (ok) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs ? '✅ Estudios y tiempos guardados con éxito.' : '✅ Studies and durations saved.'),
            backgroundColor: const Color(0xFF059669),
          ),
        );
        widget.onActualizado?.call();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs ? 'Error al guardar configuración.' : 'Error saving settings.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _abrirDialogoNuevoEstudio() {
    final isEs = I18nService.instance.isSpanish;
    final tituloCtrl = TextEditingController();
    final categoriaCtrl = TextEditingController(text: isEs ? 'Procedimientos en Consulta' : 'In-Office Procedures');
    int minutos = 15;

    showDialog(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final theme = FlutterFlowTheme.of(ctx);
          final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
          return AlertDialog(
            backgroundColor: theme.cardSurface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              isEs ? 'Agregar Nuevo Estudio / Procedimiento' : 'Add New Study / Procedure',
              style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.bold, color: theme.primaryText),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: tituloCtrl,
                  style: TextStyle(color: theme.primaryText),
                  decoration: InputDecoration(
                    labelText: isEs ? 'Nombre del Estudio o Procedimiento' : 'Study or Procedure Name',
                    hintText: isEs ? 'Ej: Fondo de Ojo, Biopsia Punch' : 'E.g.: Fundus Exam, Punch Biopsy',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: categoriaCtrl,
                  style: TextStyle(color: theme.primaryText),
                  decoration: InputDecoration(
                    labelText: isEs ? 'Categoría o Área' : 'Category or Area',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(isEs ? 'Tiempo que suma:' : 'Additional time:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: theme.primaryText)),
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(Icons.remove_circle_outline, color: accentBlue),
                          onPressed: () {
                            if (minutos > 5) setDlgState(() => minutos -= 5);
                          },
                        ),
                        Text('$minutos min', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: theme.primaryText)),
                        IconButton(
                          icon: Icon(Icons.add_circle_outline, color: accentBlue),
                          onPressed: () {
                            if (minutos < 180) setDlgState(() => minutos += 5);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dlgCtx),
                child: Text(isEs ? 'Cancelar' : 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final nombre = tituloCtrl.text.trim();
                  if (nombre.isNotEmpty) {
                    setState(() {
                      _estudios.add(
                        DoctorEstudioConfig(
                          id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                          titulo: nombre,
                          categoria: categoriaCtrl.text.trim(),
                          duracionMinutos: minutos,
                          activo: true,
                          icono: Icons.star_rounded,
                        ),
                      );
                    });
                    Navigator.pop(dlgCtx);
                  }
                },
                child: Text(isEs ? 'Agregar' : 'Add'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: theme.cardSurface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 680),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.20 : 0.10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.biotech_rounded, color: accentBlue, size: 24),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEs ? 'Estudios y Procedimientos' : 'Studies & Procedures',
                              style: GoogleFonts.plusJakartaSans(fontSize: 16.5, fontWeight: FontWeight.bold, color: theme.primaryText),
                            ),
                            Text(
                              isEs ? 'Personaliza qué estudios realizas y sus tiempos' : 'Customize the studies you perform and their durations',
                              style: TextStyle(fontSize: 11.5, color: theme.secondaryText),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: theme.secondaryText),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Barra de acciones superiores
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEs
                      ? '${_estudios.where((e) => e.activo).length} de ${_estudios.length} activos'
                      : '${_estudios.where((e) => e.activo).length} of ${_estudios.length} active',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: accentBlue),
                ),
                TextButton.icon(
                  onPressed: _abrirDialogoNuevoEstudio,
                  icon: Icon(Icons.add_rounded, size: 16, color: accentBlue),
                  label: Text(isEs ? 'Crear Estudio' : 'Create Study', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: accentBlue)),
                ),
              ],
            ),
            Divider(height: 16, color: theme.borderColor),

            // Lista con selector de switch y tiempo
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: _estudios.length,
                      itemBuilder: (ctx, idx) {
                        final e = _estudios[idx];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: e.activo ? theme.surfaceTint : theme.cardSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: e.activo ? const Color(0xFF0284C7).withValues(alpha: 0.45) : theme.borderColor,
                            ),
                          ),
                          child: Row(
                            children: [
                              Switch(
                                value: e.activo,
                                activeThumbColor: const Color(0xFF0284C7),
                                onChanged: (val) {
                                  setState(() => e.activo = val);
                                },
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.titulo,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: e.activo ? theme.primaryText : theme.secondaryText,
                                      ),
                                    ),
                                    Text(
                                      e.categoria,
                                      style: TextStyle(fontSize: 11, color: theme.secondaryText),
                                    ),
                                  ],
                                ),
                              ),
                              // Selector de tiempo incremental
                              if (e.activo)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () {
                                        if (e.duracionMinutos > 5) {
                                          setState(() => e.duracionMinutos -= 5);
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: Icon(Icons.remove_circle_outline, size: 18, color: accentBlue),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.20 : 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '+${e.duracionMinutos}m',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11.5,
                                          color: accentBlue,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () {
                                        if (e.duracionMinutos < 180) {
                                          setState(() => e.duracionMinutos += 5);
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: Icon(Icons.add_circle_outline, size: 18, color: accentBlue),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),

            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: () async {
                    final res = await DoctorStudiesService.instance
                        .restablecerPredeterminados(widget.idDoctor);
                    setState(() => _estudios = res);
                  },
                  child: Text(isEs ? 'Restablecer' : 'Reset', style: TextStyle(color: theme.secondaryText, fontSize: 12)),
                ),
                const Spacer(),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(isEs ? 'Cancelar' : 'Cancel'),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _isSaving ? null : _guardarCambios,
                  icon: _isSaving
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.save_rounded, size: 16),
                  label: Text(isEs ? 'Guardar Estudios' : 'Save Studies', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
