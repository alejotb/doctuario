import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '/components/map_location_picker_dialog.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/i18n_service.dart';
import '/services/location_maps_service.dart';
import '/services/medical_centers_service.dart';
import '/services/venezuela_locations.dart';
import 'doctor_setup_sede_item_model.dart';
import 'doctor_setup_ui_helpers.dart';

/// Tarjeta configurable para una Sede médica específica con sus propios
/// datos de ubicación, centro médico, días y horarios de atención.
class DoctorSetupSedeCard extends StatelessWidget {
  final int index;
  final DoctorSetupSedeEntry sede;
  final String doctorNombre;
  final List<DoctorSetupSedeEntry> todasLasSedes;
  final List<CentroMedicoItem> centrosMedicos;
  final bool cargandoCentros;
  final VoidCallback onMostrarModalCrearCentro;
  final VoidCallback onEstadoChanged;
  final VoidCallback onCiudadChanged;
  final VoidCallback onEliminarSede;
  final VoidCallback onActualizarUI;

  const DoctorSetupSedeCard({
    super.key,
    required this.index,
    required this.sede,
    this.doctorNombre = '',
    required this.todasLasSedes,
    required this.centrosMedicos,
    required this.cargandoCentros,
    required this.onMostrarModalCrearCentro,
    required this.onEstadoChanged,
    required this.onCiudadChanged,
    required this.onEliminarSede,
    required this.onActualizarUI,
  });

  Future<void> _seleccionarHora(BuildContext context, bool esInicio) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: esInicio ? sede.horaInicio : sede.horaFin,
    );
    if (!context.mounted) return;
    if (picked != null) {
      for (final dia in sede.diasSeleccionados) {
        final conflicto = DoctorSetupSedeEntry.verificarConflictoHorario(
          todasLasSedes: todasLasSedes, indexSedeActual: index, dia: dia,
          inicio: esInicio ? picked : sede.horaInicio, fin: esInicio ? sede.horaFin : picked,
        );
        if (conflicto != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('⚠️ $conflicto'), backgroundColor: Colors.orange.shade800));
          return;
        }
      }
      if (esInicio) { sede.horaInicio = picked; } else { sede.horaFin = picked; }
      onActualizarUI();
    }
  }

  Future<void> _seleccionarHoraAlmuerzo(BuildContext context, bool esInicio) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: esInicio ? sede.horaInicioAlmuerzo : sede.horaFinAlmuerzo,
    );
    if (picked != null) {
      if (esInicio) { sede.horaInicioAlmuerzo = picked; } else { sede.horaFinAlmuerzo = picked; }
      onActualizarUI();
    }
  }

  void _onToggleDia(BuildContext context, int dia, bool selected) {
    final isEs = I18nService.instance.isSpanish;
    if (selected) {
      final conflicto = DoctorSetupSedeEntry.verificarConflictoHorario(
        todasLasSedes: todasLasSedes, indexSedeActual: index, dia: dia,
        inicio: sede.horaInicio, fin: sede.horaFin,
      );
      if (conflicto != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('⚠️ $conflicto'), backgroundColor: Colors.orange.shade800, duration: const Duration(seconds: 4)));
        return;
      }
      sede.diasSeleccionados.add(dia);
    } else {
      if (sede.diasSeleccionados.length > 1) {
        sede.diasSeleccionados.remove(dia);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs ? '⚠️ Cada sede debe tener al menos un día asignado.' : '⚠️ Each clinic must have at least one day assigned.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
    onActualizarUI();
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final estados = VenezuelaLocations.getEstados();
    final diasOcupadosOtraSede = DoctorSetupSedeEntry.getMapaDiasOcupados(todasLasSedes, excluirIndex: index);
    final diasLibres = DoctorSetupSedeEntry.getDiasLibresRestantes(todasLasSedes);
    final sugerenciasNombre = DoctorSetupSedeEntry.generarSugerenciasNombreConsultorio(doctorNombre);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: index == 0 ? const Color(0xFF0284C7).withValues(alpha: 0.5) : theme.borderColor,
          width: index == 0 ? 1.5 : 1.0,
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: theme.isDark ? 0.16 : 0.03), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: index == 0
                  ? const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.16 : 0.08)
                  : theme.surfaceTint,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
              border: Border(bottom: BorderSide(color: theme.borderColor)),
            ),
            child: Row(
              children: [
                Icon(Icons.store_mall_directory_rounded, color: index == 0 ? accentBlue : theme.secondaryText, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    index == 0
                        ? (isEs ? 'Sede #1 (Sede Principal)' : 'Clinic #1 (Main Location)')
                        : (isEs ? 'Sede #${index + 1}' : 'Clinic #${index + 1}'),
                    style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.bold, color: theme.primaryText),
                  ),
                ),
                if (index > 0)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: theme.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626), visualDensity: VisualDensity.compact),
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: Text(isEs ? 'Quitar Sede' : 'Remove', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                    onPressed: onEliminarSede,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DoctorSetupChoiceChip(
                        label: isEs ? 'Clínica / Hospital' : 'Clinic / Hospital',
                        subtitle: isEs ? 'Consultorio en centro de salud' : 'Office inside medical center',
                        icon: Icons.local_hospital_rounded,
                        selected: sede.tipoLugar == 'clinica',
                        onTap: () { sede.tipoLugar = 'clinica'; onActualizarUI(); },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DoctorSetupChoiceChip(
                        label: isEs ? 'Consultorio Privado' : 'Private Office',
                        subtitle: isEs ? 'Local o centro independiente' : 'Independent office or suite',
                        icon: Icons.business_rounded,
                        selected: sede.tipoLugar == 'privado',
                        onTap: () {
                          sede.tipoLugar = 'privado';
                          if (sede.nombreSedeCtrl.text.trim().isEmpty && sugerenciasNombre.isNotEmpty) {
                            sede.nombreSedeCtrl.text = sugerenciasNombre.first;
                          }
                          onActualizarUI();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(sede.estado),
                        initialValue: estados.contains(sede.estado) ? sede.estado : estados.first,
                        dropdownColor: theme.cardSurface,
                        style: TextStyle(fontSize: 12.5, color: theme.primaryText),
                        decoration: InputDecoration(labelText: isEs ? 'Estado' : 'State', isDense: true, border: const OutlineInputBorder()),
                        items: estados.map((e) => DropdownMenuItem(value: e, child: Text(e, style: TextStyle(fontSize: 12.5, color: theme.primaryText)))).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            sede.estado = val;
                            sede.ciudadesDisponibles = VenezuelaLocations.getCiudadesPorEstado(val);
                            sede.ciudad = sede.ciudadesDisponibles.isNotEmpty ? sede.ciudadesDisponibles.first : '';
                            onEstadoChanged();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('${sede.estado}_${sede.ciudad}'),
                        initialValue: sede.ciudadesDisponibles.contains(sede.ciudad) ? sede.ciudad : (sede.ciudadesDisponibles.isNotEmpty ? sede.ciudadesDisponibles.first : null),
                        dropdownColor: theme.cardSurface,
                        style: TextStyle(fontSize: 12.5, color: theme.primaryText),
                        decoration: InputDecoration(labelText: isEs ? 'Ciudad' : 'City', isDense: true, border: const OutlineInputBorder()),
                        items: sede.ciudadesDisponibles.map((c) => DropdownMenuItem(value: c, child: Text(c, style: TextStyle(fontSize: 12.5, color: theme.primaryText)))).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            sede.ciudad = val;
                            onCiudadChanged();
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (sede.tipoLugar == 'clinica') ...[
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<CentroMedicoItem>(
                          key: ValueKey(sede.centroSeleccionado?.id ?? 'none'),
                          initialValue: centrosMedicos.any((c) => c.id == sede.centroSeleccionado?.id)
                              ? centrosMedicos.firstWhere((c) => c.id == sede.centroSeleccionado?.id)
                              : (centrosMedicos.isNotEmpty ? centrosMedicos.first : null),
                          dropdownColor: theme.cardSurface,
                          style: TextStyle(fontSize: 12.5, color: theme.primaryText),
                          decoration: InputDecoration(labelText: isEs ? 'Clínica / Centro Médico' : 'Clinic / Medical Center', isDense: true, border: const OutlineInputBorder()),
                          items: centrosMedicos.map((cm) => DropdownMenuItem(value: cm, child: Text(cm.nombre, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: theme.primaryText)))).toList(),
                          onChanged: (val) {
                            sede.centroSeleccionado = val;
                            onActualizarUI();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: isEs ? 'Crear nuevo centro médico' : 'Create new medical center',
                        icon: Icon(Icons.add_business_rounded, color: accentBlue),
                        onPressed: onMostrarModalCrearCentro,
                      ),
                    ],
                  ),
                ] else ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: sede.nombreSedeCtrl,
                        style: TextStyle(color: theme.primaryText),
                        decoration: InputDecoration(
                          labelText: isEs ? 'Nombre del Consultorio Privado' : 'Private Office Name',
                          hintText: isEs ? 'Ej. Consultorio de Dr. Mendoza' : 'E.g. Dr. Mendoza Medical Office',
                          helperText: isEs ? 'Sugerencia automática de tu consultorio.' : 'Automatic suggestion for your office.',
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: sugerenciasNombre.map((sug) => ActionChip(
                          avatar: Icon(Icons.auto_awesome, size: 13, color: accentBlue),
                          label: Text(sug, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: accentBlue)),
                          backgroundColor: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.18 : 0.10),
                          side: BorderSide(color: const Color(0xFF0284C7).withValues(alpha: 0.45)),
                          onPressed: () {
                            sede.nombreSedeCtrl.text = sug;
                            onActualizarUI();
                          },
                        )).toList(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: sede.direccionCtrl,
                          style: TextStyle(color: theme.primaryText),
                          decoration: InputDecoration(
                            labelText: isEs ? 'Dirección o Punto de Referencia' : 'Address or Landmark',
                            hintText: isEs ? 'Calle, avenida, edificio...' : 'Street, avenue, building...',
                            isDense: true,
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.pin_drop_rounded, size: 18),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: const Color(0xFF0284C7), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        tooltip: isEs ? 'Seleccionar ubicación en el mapa' : 'Select location on map',
                        icon: const Icon(Icons.map_rounded, color: Colors.white, size: 20),
                        onPressed: () async {
                          final dir = sede.direccionCtrl.text.trim();
                          final nombre = sede.nombreSedeCtrl.text.trim();
                          final result = await MapLocationPickerDialog.mostrar(
                            context,
                            direccionInicial: dir.isNotEmpty ? dir : nombre,
                            ciudadInicial: sede.ciudad,
                            estadoInicial: sede.estado,
                            latitudInicial: sede.latitud,
                            longitudInicial: sede.longitud,
                          );
                          if (result != null && context.mounted) {
                            sede.direccionCtrl.text = result.direccion;
                            sede.latitud = result.latitud;
                            sede.longitud = result.longitud;
                            final mEstado = VenezuelaLocations.matchEstado(result.estado);
                            if (mEstado != null) {
                              sede.estado = mEstado;
                              sede.ciudadesDisponibles = VenezuelaLocations.getCiudadesPorEstado(mEstado);
                              final mCiudad = VenezuelaLocations.matchCiudad(result.ciudad, mEstado);
                              if (mCiudad != null) sede.ciudad = mCiudad;
                            }
                            onActualizarUI();
                          }
                        },
                      ),
                    ],
                  ),
                  if (sede.latitud != null && sede.longitud != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: InkWell(
                        onTap: () => LocationMapsService.abrirGoogleMaps(
                          latitud: sede.latitud, longitud: sede.longitud,
                          direccion: sede.direccionCtrl.text, ciudad: sede.ciudad, estado: sede.estado,
                        ),
                        child: Row(children: [
                          const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 15),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              isEs
                                  ? 'GPS: (${sede.latitud!.toStringAsFixed(4)}, ${sede.longitud!.toStringAsFixed(4)}) • Toca para previsualizar'
                                  : 'GPS: (${sede.latitud!.toStringAsFixed(4)}, ${sede.longitud!.toStringAsFixed(4)}) • Tap to preview',
                              style: TextStyle(fontSize: 11, color: theme.isDark ? const Color(0xFF34D399) : const Color(0xFF047857), fontWeight: FontWeight.bold),
                            ),
                          ),
                        ]),
                      ),
                    ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: sede.pisoCtrl,
                        style: TextStyle(color: theme.primaryText),
                        decoration: InputDecoration(labelText: isEs ? 'Piso / Nivel (Opcional)' : 'Floor / Level (Optional)', hintText: isEs ? 'Ej. Piso 3, PB' : 'E.g. Floor 3, GF', isDense: true, border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: sede.numeroLocalCtrl,
                        style: TextStyle(color: theme.primaryText),
                        decoration: InputDecoration(labelText: isEs ? 'Nº Local / Consultorio (Opcional)' : 'Suite / Office # (Optional)', hintText: isEs ? 'Ej. 304, Local 5' : 'E.g. 304, Suite 5', isDense: true, border: const OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: sede.telefonoCtrl,
                        keyboardType: TextInputType.phone,
                        style: TextStyle(color: theme.primaryText),
                        decoration: InputDecoration(labelText: isEs ? 'Teléfono de Contacto (Opcional)' : 'Contact Phone (Optional)', isDense: true, border: const OutlineInputBorder(), prefixIcon: const Icon(Icons.phone_rounded, size: 16)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: FilterChip(
                        label: Text(
                          sede.telefonoVisible ? (isEs ? 'Visible' : 'Visible') : (isEs ? 'Oculto' : 'Hidden'),
                          style: TextStyle(fontSize: 11, color: sede.telefonoVisible ? accentBlue : theme.secondaryText),
                        ),
                        selected: sede.telefonoVisible,
                        backgroundColor: theme.surfaceTint,
                        selectedColor: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.24 : 0.16),
                        onSelected: (val) {
                          sede.telefonoVisible = val;
                          onActualizarUI();
                        },
                      ),
                    ),
                  ],
                ),
                Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Divider(color: theme.borderColor)),
                Row(
                  children: [
                    Icon(Icons.access_time_filled_rounded, size: 18, color: theme.isDark ? const Color(0xFF34D399) : const Color(0xFF059669)),
                    const SizedBox(width: 6),
                    Text(isEs ? 'Días y Horarios en esta sede:' : 'Days & Hours at this clinic:', style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.bold, color: theme.primaryText)),
                  ],
                ),
                if (diasLibres.isNotEmpty && index > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 6),
                    child: Text(
                      isEs
                          ? 'Días libres restantes: ${diasLibres.map((d) => DoctorSetupSedeEntry.nombreDiaCorto(d)).join(", ")}'
                          : 'Remaining open days: ${diasLibres.map((d) => DoctorSetupSedeEntry.nombreDiaCorto(d)).join(", ")}',
                      style: TextStyle(fontSize: 11.5, color: theme.isDark ? const Color(0xFF34D399) : const Color(0xFF059669), fontWeight: FontWeight.w600),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(7, (i) {
                    final dia = i + 1;
                    final nombreCorto = DoctorSetupSedeEntry.nombreDiaCorto(dia);
                    final isSelected = sede.diasSeleccionados.contains(dia);
                    final nombreOtraSede = diasOcupadosOtraSede[dia];
                    return FilterChip(
                      label: Text(nombreOtraSede != null && !isSelected ? '$nombreCorto ($nombreOtraSede)' : nombreCorto),
                      selected: isSelected,
                      selectedColor: const Color(0xFF0284C7),
                      checkmarkColor: Colors.white,
                      labelStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : (nombreOtraSede != null
                                ? (theme.isDark ? const Color(0xFFFBBF24) : Colors.orange.shade800)
                                : theme.primaryText),
                      ),
                      backgroundColor: nombreOtraSede != null
                          ? const Color(0xFFD97706).withValues(alpha: theme.isDark ? 0.18 : 0.10)
                          : theme.surfaceTint,
                      side: BorderSide(
                        color: isSelected
                            ? const Color(0xFF0284C7)
                            : (nombreOtraSede != null
                                ? const Color(0xFFD97706).withValues(alpha: 0.45)
                                : theme.borderColor),
                      ),
                      onSelected: (val) => _onToggleDia(context, dia, val),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DoctorSetupTimePickerBox(
                        label: isEs ? 'Hora Inicio' : 'Start Time',
                        timeStr: DoctorSetupSedeEntry.formatearTime(sede.horaInicio),
                        icon: Icons.access_time_rounded,
                        onTap: () => _seleccionarHora(context, true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DoctorSetupTimePickerBox(
                        label: isEs ? 'Hora Fin' : 'End Time',
                        timeStr: DoctorSetupSedeEntry.formatearTime(sede.horaFin),
                        icon: Icons.access_time_filled_rounded,
                        onTap: () => _seleccionarHora(context, false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Checkbox(value: sede.tienePausaAlmuerzo, onChanged: (val) { sede.tienePausaAlmuerzo = val ?? false; onActualizarUI(); }),
                    Text(isEs ? 'Pausa de Almuerzo' : 'Lunch Break', style: TextStyle(fontSize: 12, color: theme.primaryText)),
                    if (sede.tienePausaAlmuerzo) ...[
                      const SizedBox(width: 8),
                      TextButton(onPressed: () => _seleccionarHoraAlmuerzo(context, true), child: Text(DoctorSetupSedeEntry.formatearTime(sede.horaInicioAlmuerzo), style: const TextStyle(fontSize: 11.5))),
                      Text('-', style: TextStyle(fontSize: 11, color: theme.secondaryText)),
                      TextButton(onPressed: () => _seleccionarHoraAlmuerzo(context, false), child: Text(DoctorSetupSedeEntry.formatearTime(sede.horaFinAlmuerzo), style: const TextStyle(fontSize: 11.5))),
                    ],
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(sede.modalidadAtencion),
                        initialValue: sede.modalidadAtencion,
                        dropdownColor: theme.cardSurface,
                        style: TextStyle(fontSize: 12, color: theme.primaryText),
                        decoration: InputDecoration(labelText: isEs ? 'Modalidad' : 'Mode', isDense: true, border: const OutlineInputBorder()),
                        items: [
                          DropdownMenuItem(value: 'cita_previa', child: Text(isEs ? 'Por Horario (Cita Previa)' : 'Fixed Time (Appointment)', style: TextStyle(fontSize: 12, color: theme.primaryText))),
                          DropdownMenuItem(value: 'orden_llegada', child: Text(isEs ? 'Orden de Llegada (Cupos)' : 'Walk-in Order (Quota)', style: TextStyle(fontSize: 12, color: theme.primaryText))),
                        ],
                        onChanged: (val) { if (val != null) { sede.modalidadAtencion = val; onActualizarUI(); } },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<int>(
                        key: ValueKey(sede.duracionMinutos),
                        initialValue: sede.duracionMinutos,
                        dropdownColor: theme.cardSurface,
                        style: TextStyle(fontSize: 12, color: theme.primaryText),
                        decoration: InputDecoration(labelText: isEs ? 'Duración' : 'Duration', isDense: true, border: const OutlineInputBorder()),
                        items: const [15, 20, 30, 45, 60].map((m) => DropdownMenuItem(value: m, child: Text('$m min', style: TextStyle(fontSize: 12, color: theme.primaryText)))).toList(),
                        onChanged: (val) { if (val != null) { sede.duracionMinutos = val; onActualizarUI(); } },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
