import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/doctor_studies_service.dart';
import '../../../services/i18n_service.dart';

/// Sección para configurar la duración de la cita y seleccionar o añadir estudios/exámenes médicos.
class AppointmentDurationStudiesSection extends StatefulWidget {
  const AppointmentDurationStudiesSection({
    super.key,
    this.idDoctor = '',
    required this.duracionMinutos,
    required this.onDuracionChanged,
    required this.estudiosSeleccionados,
    required this.onEstudiosChanged,
    this.especialidadDoctor,
  });

  final String idDoctor;
  final int duracionMinutos;
  final ValueChanged<int> onDuracionChanged;
  final List<String> estudiosSeleccionados;
  final ValueChanged<List<String>> onEstudiosChanged;
  final String? especialidadDoctor;

  @override
  State<AppointmentDurationStudiesSection> createState() =>
      _AppointmentDurationStudiesSectionState();
}

class _AppointmentDurationStudiesSectionState
    extends State<AppointmentDurationStudiesSection> {
  final TextEditingController _nuevoEstudioCtrl = TextEditingController();
  final TextEditingController _duracionPersonalizadaCtrl =
      TextEditingController();
  bool _mostrarCampoPersonalizado = false;
  List<_EstudioFrecuente> _estudiosDoctor = [];

  @override
  void initState() {
    super.initState();
    _cargarEstudiosDelDoctor();
  }

  Future<void> _cargarEstudiosDelDoctor() async {
    if (widget.idDoctor.trim().isEmpty) return;
    try {
      final todos = await DoctorStudiesService.instance
          .obtenerEstudiosConfigurados(widget.idDoctor);
      final activos = todos.where((e) => e.activo).toList();
      if (mounted) {
        setState(() {
          _estudiosDoctor = activos
              .map((e) => _EstudioFrecuente(e.titulo, e.duracionMinutos, e.categoria))
              .toList();
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nuevoEstudioCtrl.dispose();
    _duracionPersonalizadaCtrl.dispose();
    super.dispose();
  }

  /// Retorna únicamente los estudios configurados y activos del médico.
  List<_EstudioFrecuente> _obtenerEstudiosRecomendados() {
    return _estudiosDoctor;
  }

  void _agregarEstudioManual() {
    final txt = _nuevoEstudioCtrl.text.trim();
    if (txt.isEmpty) return;

    if (!widget.estudiosSeleccionados.contains(txt)) {
      final nueva = List<String>.from(widget.estudiosSeleccionados)..add(txt);
      widget.onEstudiosChanged(nueva);

      // Si la duración actual es de 30 min estándar, sugerir aumentar a 45 min
      if (widget.duracionMinutos <= 30) {
        widget.onDuracionChanged(45);
      }
    }
    _nuevoEstudioCtrl.clear();
  }

  void _toggleEstudio(_EstudioFrecuente estudio) {
    final nueva = List<String>.from(widget.estudiosSeleccionados);
    if (nueva.contains(estudio.nombre)) {
      nueva.remove(estudio.nombre);
      final reducida = (widget.duracionMinutos - estudio.minutosSugeridos).clamp(15, 300);
      widget.onDuracionChanged(reducida);
    } else {
      nueva.add(estudio.nombre);
      final sumada = (widget.duracionMinutos + estudio.minutosSugeridos).clamp(15, 300);
      widget.onDuracionChanged(sumada);
    }
    widget.onEstudiosChanged(nueva);
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final purpleFg = theme.isDark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9);
    final estudiosRecomendados = _obtenerEstudiosRecomendados();
    final presetsDuracion = [15, 30, 45, 60, 90, 120];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.surfaceTint,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Selector de Duración
          Row(
            children: [
              Icon(Icons.timer_outlined, size: 18, color: accentBlue),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isEs ? 'Duración de la Cita:' : 'Appointment Duration:',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: theme.primaryText,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.22 : 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${widget.duracionMinutos} min',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: accentBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isEs
                ? 'El estándar es 30 min. Para estudios o procedimientos puedes extender el tiempo:'
                : 'Default is 30 min. For studies or procedures you can extend duration:',
            style: TextStyle(fontSize: 11, color: theme.secondaryText),
          ),
          const SizedBox(height: 8),

          // Chips rápidos de duración
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ...presetsDuracion.map((mins) {
                final esActivo = widget.duracionMinutos == mins && !_mostrarCampoPersonalizado;
                String label;
                if (mins == 30) {
                  label = isEs ? '30 min (Estándar)' : '30 min (Standard)';
                } else if (mins == 60) {
                  label = '60 min (1 h)';
                } else if (mins == 90) {
                  label = '90 min (1.5 h)';
                } else if (mins == 120) {
                  label = '120 min (2 h)';
                } else {
                  label = '$mins min';
                }

                return ChoiceChip(
                  label: Text(label, style: TextStyle(fontSize: 11, fontWeight: esActivo ? FontWeight.bold : FontWeight.normal)),
                  selected: esActivo,
                  selectedColor: const Color(0xFF0284C7),
                  backgroundColor: theme.cardSurface,
                  labelStyle: TextStyle(color: esActivo ? Colors.white : theme.primaryText),
                  onSelected: (_) {
                    setState(() => _mostrarCampoPersonalizado = false);
                    widget.onDuracionChanged(mins);
                  },
                );
              }),
              ChoiceChip(
                label: Text(isEs ? '⏱️ Otro' : '⏱️ Custom', style: const TextStyle(fontSize: 11)),
                selected: _mostrarCampoPersonalizado,
                onSelected: (val) {
                  setState(() => _mostrarCampoPersonalizado = val);
                },
              ),
            ],
          ),

          // Campo para duración personalizada si se elige "Otro"
          if (_mostrarCampoPersonalizado) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _duracionPersonalizadaCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isEs ? 'Minutos personalizados (ej: 40, 75)' : 'Custom minutes (e.g. 40, 75)',
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final mins = int.tryParse(_duracionPersonalizadaCtrl.text.trim());
                    if (mins != null && mins > 0) {
                      widget.onDuracionChanged(mins);
                    }
                  },
                  child: Text(isEs ? 'Aplicar' : 'Apply', style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: theme.borderColor),
          ),

          // 2. Estudios y Procedimientos
          Row(
            children: [
              const Icon(Icons.biotech_rounded, size: 18, color: Color(0xFF7C3AED)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isEs ? 'Estudios o Procedimientos:' : 'Studies or Procedures:',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: theme.primaryText,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.estudiosSeleccionados.isNotEmpty) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withValues(alpha: theme.isDark ? 0.25 : 0.14),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${widget.estudiosSeleccionados.length} ${isEs ? "selec." : "sel."}',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: purpleFg),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isEs
                ? 'Selecciona los exámenes que se le realizarán al paciente para preparar los insumos y ajustar el tiempo:'
                : 'Select studies to prepare supplies and adjust appointment duration:',
            style: TextStyle(fontSize: 11, color: theme.secondaryText),
          ),
          const SizedBox(height: 8),

          // Chips de estudios recomendados
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: estudiosRecomendados.map((est) {
              final seleccionado = widget.estudiosSeleccionados.contains(est.nombre);
              return FilterChip(
                selected: seleccionado,
                selectedColor: const Color(0xFF7C3AED).withValues(alpha: theme.isDark ? 0.25 : 0.15),
                backgroundColor: theme.cardSurface,
                checkmarkColor: purpleFg,
                label: Text(
                  '${est.nombre} (+${est.minutosSugeridos}m)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: seleccionado ? FontWeight.bold : FontWeight.w500,
                    color: seleccionado ? purpleFg : theme.primaryText,
                  ),
                ),
                onSelected: (_) => _toggleEstudio(est),
              );
            }).toList(),
          ),

          // Estudios agregados manualmente que no están en el catálogo predeterminado
          if (widget.estudiosSeleccionados.any((nombre) => !estudiosRecomendados.any((e) => e.nombre == nombre))) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: widget.estudiosSeleccionados
                  .where((nombre) => !estudiosRecomendados.any((e) => e.nombre == nombre))
                  .map((custom) => Chip(
                        label: Text(custom, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: purpleFg)),
                        backgroundColor: const Color(0xFF7C3AED).withValues(alpha: theme.isDark ? 0.22 : 0.12),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () {
                          final nueva = List<String>.from(widget.estudiosSeleccionados)..remove(custom);
                          widget.onEstudiosChanged(nueva);
                        },
                      ))
                  .toList(),
            ),
          ],

          const SizedBox(height: 10),

          // Input para agregar estudio personalizado
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nuevoEstudioCtrl,
                  decoration: InputDecoration(
                    hintText: isEs ? 'Añadir otro estudio o procedimiento...' : 'Add another study or procedure...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    prefixIcon: const Icon(Icons.add_task_rounded, size: 16),
                  ),
                  onSubmitted: (_) => _agregarEstudioManual(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                icon: const Icon(Icons.add, size: 18),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
                tooltip: isEs ? 'Agregar a la lista' : 'Add to list',
                onPressed: _agregarEstudioManual,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EstudioFrecuente {
  final String nombre;
  final int minutosSugeridos;
  final String categoria;

  const _EstudioFrecuente(this.nombre, this.minutosSugeridos, this.categoria);
}
