import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/i18n_service.dart';
import '../../services/medical_exam_service.dart';
import '../../services/venezuela_locations.dart';

/// Modal dialog for selecting a patient, picking specific study category and name, and uploading file with status 'por_revisar'.
class UploadPatientStudyDialog extends StatefulWidget {
  final String idSecretaria;
  final String? idDoctor;
  final VoidCallback? onExamenSubido;

  const UploadPatientStudyDialog({
    super.key,
    required this.idSecretaria,
    this.idDoctor,
    this.onExamenSubido,
  });

  static Future<void> show({
    required BuildContext context,
    required String idSecretaria,
    String? idDoctor,
    VoidCallback? onExamenSubido,
  }) => showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => UploadPatientStudyDialog(
      idSecretaria: idSecretaria,
      idDoctor: idDoctor,
      onExamenSubido: onExamenSubido,
    ),
  );

  @override
  State<UploadPatientStudyDialog> createState() => _UploadPatientStudyDialogState();
}

class _UploadPatientStudyDialogState extends State<UploadPatientStudyDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _tituloOtroCtrl = TextEditingController();
  final TextEditingController _notasCtrl = TextEditingController();
  final TextEditingController _correoFamiliarCtrl = TextEditingController();

  List<UsuariosRow> _pacientesEncontrados = [];
  UsuariosRow? _pacienteSeleccionado;
  bool _buscando = false;
  PlatformFile? _archivoSeleccionado;
  late String _categoriaSeleccionada;
  String? _estudioEspecificoSeleccionado;
  bool _esOtroEstudioPersonalizado = false;
  bool _guardando = false;
  bool _compartirConPaciente = true;

  @override
  void initState() {
    super.initState();
    final categorias = MedicalExamService.catalogoEstudiosPorTipo.keys.toList();
    _categoriaSeleccionada = categorias.first;
    final estudios = MedicalExamService.catalogoEstudiosPorTipo[_categoriaSeleccionada] ?? [];
    if (estudios.isNotEmpty) _estudioEspecificoSeleccionado = estudios.first;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _tituloOtroCtrl.dispose();
    _notasCtrl.dispose();
    _correoFamiliarCtrl.dispose();
    super.dispose();
  }

  Future<void> _buscarPacientes(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      if (mounted) setState(() => _pacientesEncontrados = []);
      return;
    }
    setState(() => _buscando = true);
    try {
      final docClient = DualDatabaseConfig.instance.doctorClient;
      final qNorm = VenezuelaLocations.normalize(q);
      final Map<String, UsuariosRow> merged = {};
      bool matchesRow(UsuariosRow r) =>
          VenezuelaLocations.containsIgnoreAccents(r.nombre, qNorm) ||
          VenezuelaLocations.containsIgnoreAccents(r.cedula, qNorm) ||
          VenezuelaLocations.containsIgnoreAccents(r.telefono, qNorm);

      try {
        final resPac = await docClient.from('pacientes').select().limit(120);
        for (final d in (resPac as List)) {
          final r = UsuariosRow(Map<String, dynamic>.from(d));
          if (matchesRow(r)) {
            merged[r.id] = r;
            if (merged.length >= 10) break;
          }
        }
      } catch (_) {}

      try {
        final resUsr = await docClient.from('usuarios').select().limit(120);
        for (final d in (resUsr as List)) {
          final r = UsuariosRow(Map<String, dynamic>.from(d));
          if (matchesRow(r) && !merged.containsKey(r.id)) {
            merged[r.id] = r;
            if (merged.length >= 12) break;
          }
        }
      } catch (_) {}

      if (mounted) setState(() { _pacientesEncontrados = merged.values.take(10).toList(); _buscando = false; });
    } catch (_) {
      if (mounted) setState(() => _buscando = false);
    }
  }

  Future<void> _seleccionarArchivo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );

    if (result != null && result.files.isNotEmpty && result.files.first.bytes != null) {
      setState(() => _archivoSeleccionado = result.files.first);
    }
  }

  Future<void> _subirEstudio() async {
    final isEs = context.isEs;
    if (_pacienteSeleccionado == null) {
      _mostrarAlerta(isEs ? 'Por favor selecciona un paciente.' : 'Please select a patient.');
      return;
    }
    if (_archivoSeleccionado == null || _archivoSeleccionado!.bytes == null) {
      _mostrarAlerta(isEs
          ? 'Debes adjuntar el archivo del estudio (PDF, Imagen o formato médico).'
          : 'You must attach the study file (PDF, image, or medical format).');
      return;
    }

    String tituloFinal = _estudioEspecificoSeleccionado ?? (isEs ? 'Estudio Clínico' : 'Clinical Study');
    if (_esOtroEstudioPersonalizado) {
      final custom = _tituloOtroCtrl.text.trim();
      if (custom.isEmpty) {
        _mostrarAlerta(isEs ? 'Ingresa el nombre específico del estudio.' : 'Enter the specific study name.');
        return;
      }
      tituloFinal = custom;
    }

    setState(() => _guardando = true);
    try {
      final bytes = _archivoSeleccionado!.bytes as Uint8List;
      await MedicalExamService().subirExamen(
        idPaciente: _pacienteSeleccionado!.id,
        subidoPorUsuarioId: widget.idSecretaria,
        idDoctor: widget.idDoctor,
        titulo: tituloFinal,
        tipoExamen: _categoriaSeleccionada,
        fileName: _archivoSeleccionado!.name,
        fileBytes: bytes,
        notas: _notasCtrl.text.trim().isNotEmpty ? _notasCtrl.text.trim() : null,
        estadoInicial: 'por_revisar',
        compartirConPaciente: _compartirConPaciente,
        correoFamiliar: _correoFamiliarCtrl.text.trim().isNotEmpty ? _correoFamiliarCtrl.text.trim() : null,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs
                ? '✅ Estudio registrado con estatus "Por revisar".'
                : '✅ Study saved with status "Pending review".'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
        widget.onExamenSubido?.call();
      }
    } catch (e) {
      _mostrarAlerta('${isEs ? "Error al subir el estudio" : "Error uploading study"}: $e');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  void _mostrarAlerta(String mensaje) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(mensaje), backgroundColor: const Color(0xFFEF4444)),
  );

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    return Dialog(
      backgroundColor: theme.cardSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, theme, isEs),
              Divider(height: 20, color: theme.borderColor),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildPacienteSelectorSection(theme, isEs),
                      const SizedBox(height: 14),
                      _buildEstudioSelectionSection(theme, isEs),
                      const SizedBox(height: 14),
                      _buildFileAttachmentSection(theme, isEs),
                      const SizedBox(height: 14),
                      _buildSharingConfigSection(theme, isEs),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _buildActionButtons(context, theme, isEs),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, FlutterFlowTheme theme, bool isEs) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.22 : 0.12), borderRadius: BorderRadius.circular(8)),
          child: const Icon(Icons.upload_file_rounded, color: Color(0xFF0284C7), size: 22),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isEs ? 'Subir Estudio del Paciente' : 'Upload Patient Study', style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.bold, color: theme.primaryText)),
              Text(isEs ? 'Selecciona el estudio (quedará por revisar)' : 'Select the study (will be pending review)', style: GoogleFonts.plusJakartaSans(fontSize: 11, color: theme.secondaryText)),
            ],
          ),
        ),
        IconButton(onPressed: _guardando ? null : () => Navigator.pop(context), icon: Icon(Icons.close, size: 20, color: theme.secondaryText)),
      ],
    );
  }

  Widget _buildPacienteSelectorSection(FlutterFlowTheme theme, bool isEs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isEs ? '1. Seleccionar Paciente' : '1. Select Patient', style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.bold, color: theme.primaryText)),
        const SizedBox(height: 6),
        if (_pacienteSeleccionado != null)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: theme.isDark ? 0.16 : 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_pacienteSeleccionado!.nombre ?? (isEs ? 'Sin nombre' : 'Unnamed'), style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, fontSize: 13, color: theme.primaryText)),
                      Text('ID: ${_pacienteSeleccionado!.cedula ?? "N/D"} | Tel: ${_pacienteSeleccionado!.telefono ?? "N/D"}',
                          style: GoogleFonts.plusJakartaSans(fontSize: 11, color: theme.secondaryText)),
                    ],
                  ),
                ),
                TextButton(onPressed: () => setState(() => _pacienteSeleccionado = null), child: Text(isEs ? 'Cambiar' : 'Change', style: const TextStyle(fontSize: 12))),
              ],
            ),
          )
        else ...[
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: isEs ? 'Buscar paciente por nombre o cédula...' : 'Search patient by name or ID...',
              prefixIcon: const Icon(Icons.search, size: 18),
              suffixIcon: _buscando ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onChanged: _buscarPacientes,
          ),
          if (_pacientesEncontrados.isNotEmpty) ...[
            const SizedBox(height: 4),
            Container(
              constraints: const BoxConstraints(maxHeight: 140),
              decoration: BoxDecoration(color: theme.surfaceTint, borderRadius: BorderRadius.circular(8), border: Border.all(color: theme.borderColor)),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _pacientesEncontrados.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: theme.borderColor),
                itemBuilder: (context, idx) {
                  final p = _pacientesEncontrados[idx];
                  return ListTile(
                    dense: true,
                    title: Text(p.nombre ?? (isEs ? 'Sin nombre' : 'Unnamed'), style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, fontSize: 13, color: theme.primaryText)),
                    subtitle: Text('ID: ${p.cedula ?? "N/D"} • ${p.telefono ?? "N/D"}', style: TextStyle(fontSize: 11, color: theme.secondaryText)),
                    onTap: () => setState(() { _pacienteSeleccionado = p; _pacientesEncontrados = []; _searchCtrl.clear(); }),
                  );
                },
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildEstudioSelectionSection(FlutterFlowTheme theme, bool isEs) {
    final categorias = MedicalExamService.catalogoEstudiosPorTipo.keys.toList();
    final estudiosDisponibles = MedicalExamService.catalogoEstudiosPorTipo[_categoriaSeleccionada] ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isEs ? '2. Clasificación del Estudio Realizado' : '2. Study Classification', style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.bold, color: theme.primaryText)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _categoriaSeleccionada,
          dropdownColor: theme.cardSurface,
          decoration: InputDecoration(
            labelText: isEs ? 'Tipo de Estudio (Categoría)' : 'Study Type (Category)',
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
          items: categorias.map((c) => DropdownMenuItem(value: c, child: Text(c, style: GoogleFonts.plusJakartaSans(fontSize: 12)))).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _categoriaSeleccionada = val;
                final lista = MedicalExamService.catalogoEstudiosPorTipo[val] ?? [];
                _estudioEspecificoSeleccionado = lista.isNotEmpty ? lista.first : null;
                _esOtroEstudioPersonalizado = _estudioEspecificoSeleccionado?.startsWith('Otro') ?? false;
              });
            }
          },
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: ValueKey(_categoriaSeleccionada),
          initialValue: _estudioEspecificoSeleccionado,
          dropdownColor: theme.cardSurface,
          decoration: InputDecoration(
            labelText: isEs ? 'Estudio Específico Realizado *' : 'Specific Study Performed *',
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
          items: estudiosDisponibles.map((e) => DropdownMenuItem(value: e, child: Text(e, style: GoogleFonts.plusJakartaSans(fontSize: 12)))).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _estudioEspecificoSeleccionado = val;
                _esOtroEstudioPersonalizado = val.startsWith('Otro');
              });
            }
          },
        ),
        if (_esOtroEstudioPersonalizado) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _tituloOtroCtrl,
            decoration: InputDecoration(
              labelText: isEs ? 'Especifica el Nombre del Estudio *' : 'Specify Study Name *',
              hintText: isEs ? 'Ej. Panel Alergénico, Resonancia de Rodilla...' : 'E.g. Allergy Panel, Knee MRI...',
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
        const SizedBox(height: 10),
        TextField(
          controller: _notasCtrl,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: isEs ? 'Notas u Observaciones Iniciales (Opcional)' : 'Initial Notes / Observations (Optional)',
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ],
    );
  }

  Widget _buildFileAttachmentSection(FlutterFlowTheme theme, bool isEs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isEs ? '3. Archivo Adjunto (PDF o Imagen)' : '3. Attached File (PDF or Image)', style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.bold, color: theme.primaryText)),
        const SizedBox(height: 6),
        InkWell(
          onTap: _seleccionarArchivo,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
            decoration: BoxDecoration(
              color: theme.surfaceTint,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _archivoSeleccionado != null ? const Color(0xFF0284C7) : theme.borderColor,
                width: 1.5,
              ),
            ),
            child: _archivoSeleccionado != null
                ? Row(
                    children: [
                      Icon(
                        _archivoSeleccionado!.extension?.toLowerCase() == 'pdf' ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
                        color: const Color(0xFF0284C7),
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${_archivoSeleccionado!.name} (${((_archivoSeleccionado!.size) / 1024).toStringAsFixed(1)} KB)',
                          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, fontSize: 12, color: theme.primaryText),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(Icons.edit, size: 16, color: theme.secondaryText),
                    ],
                  )
                : Column(
                    children: [
                      const Icon(Icons.cloud_upload_outlined, size: 28, color: Color(0xFF0284C7)),
                      const SizedBox(height: 4),
                      Text(
                        isEs ? 'Seleccionar archivo (PDF, JPG, PNG)' : 'Select file (PDF, JPG, PNG)',
                        style: GoogleFonts.plusJakartaSans(fontSize: 12, color: theme.primaryText, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildSharingConfigSection(FlutterFlowTheme theme, bool isEs) {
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(isEs ? '¿Compartir con el paciente?' : 'Share with patient?', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600, color: theme.primaryText)),
              Switch(
                value: _compartirConPaciente,
                activeThumbColor: const Color(0xFF0284C7),
                onChanged: (v) => setState(() => _compartirConPaciente = v),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            isEs
                ? 'Asocia correo de familiar/tutor si es un paciente sin correo:'
                : 'Link a family/guardian email if the patient has none:',
            style: GoogleFonts.plusJakartaSans(fontSize: 11, color: theme.secondaryText),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _correoFamiliarCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: isEs ? 'Correo familiar / tutor responsable' : 'Family / guardian email',
              hintText: isEs ? 'ej. tutor@correo.com' : 'e.g. guardian@email.com',
              prefixIcon: const Icon(Icons.family_restroom, size: 18),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, FlutterFlowTheme theme, bool isEs) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context),
          child: Text(isEs ? 'Cancelar' : 'Cancel', style: GoogleFonts.plusJakartaSans(color: theme.secondaryText, fontSize: 13)),
        ),
        const SizedBox(width: 10),
        ElevatedButton.icon(
          onPressed: _guardando ? null : _subirEstudio,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0284C7),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: _guardando
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.check_rounded, color: Colors.white, size: 16),
          label: Text(
            _guardando
                ? (isEs ? 'Subiendo...' : 'Uploading...')
                : (isEs ? 'Guardar (Por Revisar)' : 'Save (Pending Review)'),
            style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
