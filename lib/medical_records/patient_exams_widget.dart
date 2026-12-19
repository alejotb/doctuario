import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../backend/supabase/supabase.dart';
import '../flutter_flow/flutter_flow_theme.dart';
import '../services/doctor_subscription_service.dart';
import '../services/i18n_service.dart';
import '../services/medical_exam_service.dart';
import '../services/patient_account_linking_service.dart';
import '../services/venezuela_locations.dart';
import '../doctors/components/medical_exam_viewer_dialog.dart';

class PatientExamsWidget extends StatefulWidget {
  final String idPaciente;
  final String? nombrePaciente;
  final bool puedeSubir;

  const PatientExamsWidget({
    super.key,
    required this.idPaciente,
    this.nombrePaciente,
    this.puedeSubir = true,
  });

  static String routeName = 'PatientExams';
  static String routePath = '/patientExams';

  @override
  State<PatientExamsWidget> createState() => _PatientExamsWidgetState();
}

class _PatientExamsWidgetState extends State<PatientExamsWidget> {
  List<ExamenesMedicosRow> _examenes = [];
  bool _isLoading = true;
  bool _isUploading = false;
  final TextEditingController _searchCtrl = TextEditingController();
  String _tipoFiltro = 'todos';
  String _perfilFiltroId = 'todos';
  String _orden = 'fecha_desc'; // 'fecha_desc', 'fecha_asc', 'nombre_asc', 'tipo_asc'
  List<Map<String, String>> _perfilesFamiliares = [];

  @override
  void initState() {
    super.initState();
    _perfilesFamiliares = [
      {'id': widget.idPaciente, 'nombre': widget.nombrePaciente ?? 'Yo (Titular)'},
    ];
    _cargarExamenes();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ExamenesMedicosRow> get _examenesFiltrados {
    final q = VenezuelaLocations.normalize(_searchCtrl.text);
    final currentUid = SupaFlow.client.auth.currentUser?.id;
    final idsPropios = _perfilesFamiliares.map((p) => p['id']!).toSet()..add(widget.idPaciente);
    final list = _examenes.where((ex) {
      if (_perfilFiltroId != 'todos' && ex.idPaciente != _perfilFiltroId) {
        return false;
      }
      final subidoPorElPaciente = ex.subidoPorUsuarioId != null &&
          (idsPropios.contains(ex.subidoPorUsuarioId) || ex.subidoPorUsuarioId == currentUid);
      if (!subidoPorElPaciente) {
        final compartido = ex.getField<bool>('compartir_con_paciente') ?? true;
        if (!compartido || ex.estado != 'revisado') return false;
      }
      if (_tipoFiltro != 'todos') {
        final t = VenezuelaLocations.normalize(ex.tipoExamen ?? '');
        if (!t.contains(VenezuelaLocations.normalize(_tipoFiltro))) return false;
      }
      if (q.isEmpty) return true;
      final tit = VenezuelaLocations.normalize(ex.titulo ?? '');
      final tipo = VenezuelaLocations.normalize(ex.tipoExamen ?? '');
      final esp = VenezuelaLocations.normalize(ex.especialidad ?? '');
      return tit.contains(q) || tipo.contains(q) || esp.contains(q);
    }).toList();

    list.sort((a, b) {
      if (_orden == 'fecha_asc') {
        return (a.fechaEstudio ?? a.createdAt)
            .compareTo(b.fechaEstudio ?? b.createdAt);
      }
      if (_orden == 'nombre_asc') {
        return (a.titulo ?? '').toLowerCase().compareTo((b.titulo ?? '').toLowerCase());
      }
      if (_orden == 'tipo_asc') {
        return (a.tipoExamen ?? '').toLowerCase().compareTo((b.tipoExamen ?? '').toLowerCase());
      }
      return (b.fechaEstudio ?? b.createdAt)
          .compareTo(a.fechaEstudio ?? a.createdAt);
    });
    return list;
  }

  Future<void> _cargarExamenes() async {
    setState(() => _isLoading = true);
    try {
      final currentUid = SupaFlow.client.auth.currentUser?.id;
      final currentUserEmail = SupaFlow.client.auth.currentUser?.email;

      final perfiles = <Map<String, String>>[
        {'id': widget.idPaciente, 'nombre': widget.nombrePaciente ?? 'Yo (Titular)'},
      ];
      if (widget.puedeSubir && currentUid != null && currentUid.isNotEmpty) {
        try {
          final familiares = await PatientAccountLinkingService().obtenerFamiliaresDependientes(currentUid);
          for (final f in familiares) {
            if (!perfiles.any((p) => p['id'] == f.idPaciente)) {
              perfiles.add({
                'id': f.idPaciente,
                'nombre': '${f.nombre} (${f.parentesco})',
              });
            }
          }
        } catch (_) {}
      }
      _perfilesFamiliares = perfiles;

      final allExams = <ExamenesMedicosRow>[];
      final seenIds = <String>{};
      for (final p in perfiles) {
        final list = await MedicalExamService().obtenerExamenesPaciente(
          p['id']!,
          correoUsuario: currentUserEmail,
          soloCompartidos: !widget.puedeSubir,
        );
        for (final ex in list) {
          if (seenIds.add(ex.id)) allExams.add(ex);
        }
      }
      _examenes = allExams;
    } catch (e) {
      debugPrint('Error cargando exámenes: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _subirNuevoExamen() async {
    if (DoctorSubscriptionService.instance.isReadOnly) {
      DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );

    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    if (file.bytes == null) return;

    final tituloController =
        TextEditingController(text: file.name.split('.').first);
    String tipoExamen = 'Laboratorio';
    DateTime fechaRealizado = DateTime.now();
    bool compartirConDoctores = true;
    String idPacienteDestino =
        (_perfilFiltroId != 'todos' && _perfilesFamiliares.any((p) => p['id'] == _perfilFiltroId))
            ? _perfilFiltroId
            : widget.idPaciente;

    if (!mounted) return;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.upload_file, color: Colors.teal),
              SizedBox(width: 8),
              Text('Subir Examen Médico',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_perfilesFamiliares.length > 1) ...[
                  DropdownButtonFormField<String>(
                    initialValue: idPacienteDestino,
                    decoration: const InputDecoration(
                      labelText: '¿Para quién es este examen?',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person_outline_rounded, size: 18),
                    ),
                    items: _perfilesFamiliares
                        .map((p) => DropdownMenuItem<String>(
                              value: p['id'],
                              child: Text(p['nombre'] ?? 'Paciente', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setModalState(() => idPacienteDestino = val);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: tituloController,
                  decoration: const InputDecoration(
                    labelText: 'Título del Estudio / Examen',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: tipoExamen,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de Examen',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    'Laboratorio',
                    'Imagenología (Rayos X / TAC / RMN)',
                    'Cardiología (ECG / Ecocardiograma)',
                    'Ecografía / Ultrasonido',
                    'Biopsia / Patología',
                    'Otro',
                  ].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (val) {
                    if (val != null) setModalState(() => tipoExamen = val);
                  },
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: fechaRealizado,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setModalState(() => fechaRealizado = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Fecha en que se realizó',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                    ),
                    child: Text(
                      '${fechaRealizado.day.toString().padLeft(2, '0')}/${fechaRealizado.month.toString().padLeft(2, '0')}/${fechaRealizado.year}',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: Colors.teal,
                  title: const Text(
                    'Compartir con mis doctores',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Disponible para los médicos que te atiendan',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: compartirConDoctores,
                  onChanged: (val) => setModalState(() => compartirConDoctores = val),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Subir Archivo',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirmado != true) return;

    setState(() => _isUploading = true);
    try {
      final currentUserId = SupaFlow.client.auth.currentUser?.id;
      await MedicalExamService().subirExamen(
        idPaciente: idPacienteDestino,
        subidoPorUsuarioId: currentUserId,
        titulo: tituloController.text.trim(),
        tipoExamen: tipoExamen,
        fileName: file.name,
        fileBytes: file.bytes!,
        fechaEstudio: fechaRealizado,
        compartirConPaciente: compartirConDoctores,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Examen médico subido exitosamente en PDF/imagen.'),
            backgroundColor: Colors.green,
          ),
        );
      }
      _cargarExamenes();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al subir: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _editarExamen(ExamenesMedicosRow ex) async {
    final tituloController = TextEditingController(text: ex.titulo ?? '');
    const tipos = [
      'Laboratorio',
      'Imagenología (Rayos X / TAC / RMN)',
      'Cardiología (ECG / Ecocardiograma)',
      'Ecografía / Ultrasonido',
      'Biopsia / Patología',
      'Otro',
    ];
    String tipoExamen = tipos.contains(ex.tipoExamen) ? ex.tipoExamen! : 'Otro';
    DateTime fechaRealizado = ex.fechaEstudio ?? DateTime.now();
    bool compartirConDoctores = ex.getField<bool>('compartir_con_paciente') ?? true;
    String idPacienteDestino = _perfilesFamiliares.any((p) => p['id'] == ex.idPaciente)
        ? ex.idPaciente!
        : widget.idPaciente;

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.edit_outlined, color: Color(0xFF0284C7)),
              SizedBox(width: 8),
              Text('Editar Examen', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_perfilesFamiliares.length > 1) ...[
                  DropdownButtonFormField<String>(
                    initialValue: idPacienteDestino,
                    decoration: const InputDecoration(
                      labelText: '¿Para quién es este examen?',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person_outline_rounded, size: 18),
                    ),
                    items: _perfilesFamiliares
                        .map((p) => DropdownMenuItem<String>(
                              value: p['id'],
                              child: Text(p['nombre'] ?? 'Paciente', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setModalState(() => idPacienteDestino = val);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: tituloController,
                  decoration: const InputDecoration(
                    labelText: 'Título del Estudio / Examen',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: tipoExamen,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de Examen',
                    border: OutlineInputBorder(),
                  ),
                  items: tipos.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (val) {
                    if (val != null) setModalState(() => tipoExamen = val);
                  },
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: fechaRealizado,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setModalState(() => fechaRealizado = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Fecha en que se realizó',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                    ),
                    child: Text(
                      '${fechaRealizado.day.toString().padLeft(2, '0')}/${fechaRealizado.month.toString().padLeft(2, '0')}/${fechaRealizado.year}',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: Colors.teal,
                  title: const Text(
                    'Compartir con mis doctores',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: compartirConDoctores,
                  onChanged: (val) => setModalState(() => compartirConDoctores = val),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar Cambios', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirmado != true) return;
    try {
      await MedicalExamService().actualizarExamen(
        idExamen: ex.id,
        titulo: tituloController.text.trim().isEmpty ? (ex.titulo ?? 'Examen') : tituloController.text.trim(),
        tipoExamen: tipoExamen,
        fechaEstudio: fechaRealizado,
        compartirConPaciente: compartirConDoctores,
        idPaciente: idPacienteDestino,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Examen actualizado.'), backgroundColor: Colors.teal),
        );
        _cargarExamenes();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al actualizar: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _eliminarExamen(ExamenesMedicosRow ex) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Eliminar Examen', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text('¿Estás seguro de que deseas eliminar "${ex.titulo ?? 'este examen'}"? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    try {
      await MedicalExamService().eliminarExamen(
        idExamen: ex.id,
        archivoUrl: ex.archivoUrl,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🗑️ Examen eliminado.'), backgroundColor: Colors.orange),
        );
        _cargarExamenes();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al eliminar: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _abrirDescargarExamen(String url) async {
    try {
      final secureUrl = await MedicalExamService.getSecureExamUrl(url);
      final uri = Uri.parse(secureUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo abrir el archivo PDF.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al acceder al archivo: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final isModalOrSubpage = widget.nombrePaciente != null || Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: isModalOrSubpage
          ? AppBar(
              title: Text(
                widget.nombrePaciente != null
                    ? (isEs ? 'Exámenes de ${widget.nombrePaciente}' : '${widget.nombrePaciente}\'s Exams')
                    : (isEs ? 'Mis Exámenes y Estudios Médicos' : 'My Medical Exams & Studies'),
                style: GoogleFonts.mooli(fontWeight: FontWeight.bold, fontSize: 17),
              ),
              backgroundColor: theme.secondaryBackground,
              foregroundColor: theme.primaryText,
              elevation: 0.5,
            )
          : null,
      body: _isLoading || _isUploading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(
                    _isUploading
                        ? (isEs ? 'Subiendo y optimizando archivo...' : 'Uploading and optimizing file...')
                        : (isEs ? 'Cargando estudios médicos...' : 'Loading medical studies...'),
                    style: TextStyle(color: theme.secondaryText),
                  ),
                ],
              ),
            )
          : _examenes.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.picture_as_pdf_outlined,
                          size: 64, color: theme.secondaryText.withValues(alpha: 0.6)),
                      const SizedBox(height: 12),
                      Text(
                        isEs
                            ? 'No hay exámenes ni estudios médicos registrados.'
                            : 'No medical exams or studies registered yet.',
                        style: TextStyle(color: theme.secondaryText),
                      ),
                      const SizedBox(height: 16),
                      if (widget.puedeSubir)
                        ElevatedButton.icon(
                          icon: const Icon(Icons.upload_file),
                          label: Text(isEs ? 'Subir Primer Examen PDF' : 'Upload First Medical Exam'),
                          onPressed: _subirNuevoExamen,
                        ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    if (_perfilesFamiliares.length > 1)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              ChoiceChip(
                                avatar: const Icon(Icons.groups_rounded, size: 15),
                                label: Text(isEs ? 'Todos' : 'All', style: const TextStyle(fontSize: 12)),
                                selected: _perfilFiltroId == 'todos',
                                onSelected: (_) => setState(() => _perfilFiltroId = 'todos'),
                              ),
                              const SizedBox(width: 8),
                              ..._perfilesFamiliares.map((p) {
                                final pid = p['id']!;
                                final pnom = p['nombre']!;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    avatar: Icon(
                                      pid == widget.idPaciente
                                          ? Icons.person_rounded
                                          : Icons.family_restroom_rounded,
                                      size: 15,
                                    ),
                                    label: Text(pnom, style: const TextStyle(fontSize: 12)),
                                    selected: _perfilFiltroId == pid,
                                    onSelected: (_) => setState(() => _perfilFiltroId = pid),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText: isEs
                                    ? 'Buscar por nombre, tipo o especialidad...'
                                    : 'Search by name, type, or specialty...',
                                prefixIcon: const Icon(Icons.search, size: 19),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          DropdownButton<String>(
                            value: _orden,
                            underline: const SizedBox.shrink(),
                            items: [
                              DropdownMenuItem(
                                  value: 'fecha_desc',
                                  child: Text(isEs ? 'Más recientes' : 'Newest',
                                      style: const TextStyle(fontSize: 12))),
                              DropdownMenuItem(
                                  value: 'fecha_asc',
                                  child: Text(isEs ? 'Más antiguos' : 'Oldest',
                                      style: const TextStyle(fontSize: 12))),
                              DropdownMenuItem(
                                  value: 'nombre_asc',
                                  child: Text(isEs ? 'Nombre (A-Z)' : 'Name (A-Z)',
                                      style: const TextStyle(fontSize: 12))),
                              DropdownMenuItem(
                                  value: 'tipo_asc',
                                  child: Text(isEs ? 'Por tipo' : 'By type',
                                      style: const TextStyle(fontSize: 12))),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _orden = v);
                            },
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _examenesFiltrados.length,
                        itemBuilder: (context, index) {
                          final ex = _examenesFiltrados[index];
                          final fmt = (ex.formato ?? '').toLowerCase();
                          final esPdf = fmt == 'pdf' ||
                              (ex.archivoUrl?.toLowerCase().contains('.pdf') ??
                                  false);
                          final esImagen = fmt == 'imagen';

                          IconData leadingIcon = Icons.insert_drive_file_rounded;
                          Color leadingFg = Colors.teal;
                          if (esPdf) {
                            leadingIcon = Icons.picture_as_pdf_rounded;
                            leadingFg = Colors.redAccent;
                          } else if (esImagen) {
                            leadingIcon = Icons.image_rounded;
                            leadingFg = const Color(0xFF0284C7);
                          } else if (fmt == 'dicom' || fmt == 'electro_datos') {
                            leadingIcon = Icons.monitor_heart_rounded;
                            leadingFg = Colors.purpleAccent;
                          }
                          final leadingBg = leadingFg.withValues(alpha: theme.isDark ? 0.22 : 0.14);

                    return Card(
                      color: theme.cardSurface,
                      elevation: theme.isDark ? 0 : 2,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: theme.borderColor),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: leadingBg,
                          child: Icon(
                            leadingIcon,
                            color: leadingFg,
                          ),
                        ),
                        title: Text(
                          ex.titulo ?? (isEs ? 'Estudio Médico' : 'Medical Study'),
                          style: GoogleFonts.mooli(
                              fontWeight: FontWeight.bold, fontSize: 15, color: theme.primaryText),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${ex.tipoExamen ?? (isEs ? "Examen" : "Exam")} • ${isEs ? "Fecha" : "Date"}: ${ex.fechaEstudio?.toString().split(" ").first ?? (isEs ? "Reciente" : "Recent")}',
                              style: TextStyle(fontSize: 12, color: theme.secondaryText),
                            ),
                            if (ex.getField<String>('correo_familiar') != null &&
                                ex.getField<String>('correo_familiar')!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.family_restroom,
                                        size: 13, color: Color(0xFF0284C7)),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${isEs ? "Familiar" : "Relative"}: ${ex.getField<String>('correo_familiar')}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF0284C7),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (!(ex.getField<bool>('compartir_con_paciente') ?? true))
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  isEs ? '🔒 No compartido con el paciente' : '🔒 Not shared with patient',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.redAccent,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: isEs ? 'Ver e Imprimir en la Aplicación' : 'View & Print in App',
                              icon: const Icon(Icons.visibility_rounded,
                                  color: Color(0xFF0284C7)),
                              onPressed: () {
                                MedicalExamViewerDialog.show(
                                  context,
                                  examen: ex,
                                  paciente: widget.nombrePaciente != null
                                      ? UsuariosRow({
                                          'id': widget.idPaciente,
                                          'nombre': widget.nombrePaciente,
                                        })
                                      : null,
                                  onActualizado: _cargarExamenes,
                                  puedeMarcarRevisado: false,
                                );
                              },
                            ),
                            IconButton(
                              tooltip: isEs ? 'Descargar Archivo Original' : 'Download Original File',
                              icon: const Icon(Icons.download_rounded,
                                  color: Colors.teal),
                              onPressed: () {
                                if (ex.archivoUrl != null) {
                                  _abrirDescargarExamen(ex.archivoUrl!);
                                }
                              },
                            ),
                            if (widget.puedeSubir) ...[
                              IconButton(
                                tooltip: isEs ? 'Editar examen' : 'Edit exam',
                                icon: Icon(Icons.edit_outlined,
                                    color: theme.secondaryText, size: 20),
                                onPressed: () => _editarExamen(ex),
                              ),
                              IconButton(
                                tooltip: isEs ? 'Eliminar examen' : 'Delete exam',
                                icon: const Icon(Icons.delete_outline_rounded,
                                    color: Colors.redAccent, size: 20),
                                onPressed: () => _eliminarExamen(ex),
                              ),
                            ],
                          ],
                        ),
                        onTap: () {
                          MedicalExamViewerDialog.show(
                            context,
                            examen: ex,
                            paciente: widget.nombrePaciente != null
                                ? UsuariosRow({
                                    'id': widget.idPaciente,
                                    'nombre': widget.nombrePaciente,
                                  })
                                : null,
                            onActualizado: _cargarExamenes,
                            puedeMarcarRevisado: false,
                          );
                        },
                      ),
                    );
                  },
                ),
                    ),
                  ],
                ),
      floatingActionButton: widget.puedeSubir
          ? FloatingActionButton.extended(
              backgroundColor: FlutterFlowTheme.of(context).primary,
              icon: const Icon(Icons.upload_file, color: Colors.white),
              label: Text(
                isEs ? 'Subir Examen' : 'Upload Exam',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              onPressed: _subirNuevoExamen,
            )
          : null,
    );
  }
}
