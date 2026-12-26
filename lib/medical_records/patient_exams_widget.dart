import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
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
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;
    final isModalOrSubpage = widget.nombrePaciente != null || Navigator.of(context).canPop();

    final categoryOptions = <Map<String, String>>[
      {'id': 'todos', 'label': isEs ? 'Todos' : 'All'},
      {'id': 'Laboratorio', 'label': isEs ? 'Laboratorio' : 'Labs'},
      {'id': 'Imagenología', 'label': isEs ? 'Imagenología' : 'Imaging'},
      {'id': 'Cardiología', 'label': isEs ? 'Cardiología' : 'Cardiology'},
      {'id': 'Ecografía', 'label': isEs ? 'Ecografía' : 'Ultrasound'},
    ];

    final filtered = _examenesFiltrados;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: isModalOrSubpage
          ? PreferredSize(
              preferredSize: const Size.fromHeight(60),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.cardSurface,
                  border: Border(bottom: BorderSide(color: theme.borderColor)),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 12),
                        child: Row(
                          children: [
                            IconButton(
                              icon: Icon(Icons.arrow_back_rounded, color: theme.primaryText),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            Expanded(
                              child: Text(
                                widget.nombrePaciente != null
                                    ? (isEs ? 'Exámenes de ${widget.nombrePaciente}' : '${widget.nombrePaciente}\'s Exams')
                                    : (isEs ? 'Exámenes y Resultados' : 'Exams & Results'),
                                style: theme.headlineMd,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,
      body: _isLoading || _isUploading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: theme.primary),
                  const SizedBox(height: 12),
                  Text(
                    _isUploading
                        ? (isEs ? 'Subiendo y optimizando archivo...' : 'Uploading and optimizing file...')
                        : (isEs ? 'Cargando estudios médicos...' : 'Loading medical studies...'),
                    style: theme.bodyMd.copyWith(color: theme.secondaryText),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _cargarExamenes,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 24.0 : 16.0,
                  vertical: isDesktop ? 32.0 : 20.0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header + Upload CTA
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 16,
                          runSpacing: 12,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.nombrePaciente != null
                                      ? (isEs ? 'Exámenes de ${widget.nombrePaciente}' : '${widget.nombrePaciente}\'s Exams')
                                      : (isEs ? 'Exámenes y Resultados' : 'Exams & Results'),
                                  style: isDesktop ? theme.displayLg : theme.displayLgMobile,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isEs
                                      ? 'Consulta tus resultados clínicos, informes PDF y estudios compartidos.'
                                      : 'Access your clinical results, PDF reports, and shared studies.',
                                  style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                ),
                              ],
                            ),
                            if (widget.puedeSubir)
                              ElevatedButton.icon(
                                onPressed: _subirNuevoExamen,
                                icon: Icon(Icons.upload_file_outlined, size: 18, color: theme.onPrimary),
                                label: Text(
                                  isEs ? (isDesktop ? 'Subir resultado' : 'Subir') : 'Upload result',
                                  style: theme.labelLg.copyWith(color: theme.onPrimary),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: theme.primary,
                                  foregroundColor: theme.onPrimary,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // Family profile switcher (when applicable)
                        if (_perfilesFamiliares.length > 1) ...[
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                Text(
                                  isEs ? 'Paciente:' : 'Patient:',
                                  style: theme.labelMd.copyWith(color: theme.secondaryText),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: Text(
                                    isEs ? 'Todos' : 'All',
                                    style: theme.labelMd.copyWith(
                                      color: _perfilFiltroId == 'todos' ? theme.onPrimary : theme.primaryText,
                                    ),
                                  ),
                                  selected: _perfilFiltroId == 'todos',
                                  selectedColor: theme.primary,
                                  backgroundColor: theme.cardSurface,
                                  side: BorderSide(color: theme.borderColor),
                                  onSelected: (_) => setState(() => _perfilFiltroId = 'todos'),
                                ),
                                const SizedBox(width: 8),
                                ..._perfilesFamiliares.map((p) {
                                  final pid = p['id']!;
                                  final pnom = p['nombre']!;
                                  final sel = _perfilFiltroId == pid;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(
                                        pnom,
                                        style: theme.labelMd.copyWith(
                                          color: sel ? theme.onSecondary : theme.primaryText,
                                        ),
                                      ),
                                      selected: sel,
                                      selectedColor: theme.secondary,
                                      backgroundColor: theme.cardSurface,
                                      side: BorderSide(color: theme.borderColor),
                                      onSelected: (_) => setState(() => _perfilFiltroId = pid),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Category pills + search + sort
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 10,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: categoryOptions.map((cat) {
                                final sel = _tipoFiltro == cat['id'];
                                return InkWell(
                                  onTap: () => setState(() => _tipoFiltro = cat['id']!),
                                  borderRadius: BorderRadius.circular(9999),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: sel ? theme.primary : theme.cardSurface,
                                      borderRadius: BorderRadius.circular(9999),
                                      border: Border.all(color: sel ? theme.primary : theme.borderColor),
                                    ),
                                    child: Text(
                                      cat['label']!,
                                      style: theme.labelMd.copyWith(
                                        color: sel ? theme.onPrimary : theme.primaryText,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: isDesktop ? 420 : double.infinity),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 40,
                                      child: TextField(
                                        controller: _searchCtrl,
                                        onChanged: (_) => setState(() {}),
                                        style: theme.bodyMd,
                                        decoration: InputDecoration(
                                          hintText: isEs ? 'Buscar estudio...' : 'Search study...',
                                          hintStyle: theme.bodySm,
                                          prefixIcon: Icon(Icons.search_rounded, size: 18, color: theme.secondaryText),
                                          filled: true,
                                          fillColor: theme.cardSurface,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            borderSide: BorderSide(color: theme.borderColor),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            borderSide: BorderSide(color: theme.borderColor),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    height: 40,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: theme.cardSurface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: theme.borderColor),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: _orden,
                                        dropdownColor: theme.cardSurface,
                                        style: theme.labelMd.copyWith(color: theme.primaryText),
                                        items: [
                                          DropdownMenuItem(value: 'fecha_desc', child: Text(isEs ? 'Recientes' : 'Newest')),
                                          DropdownMenuItem(value: 'fecha_asc', child: Text(isEs ? 'Antiguos' : 'Oldest')),
                                          DropdownMenuItem(value: 'nombre_asc', child: Text(isEs ? 'A–Z' : 'A–Z')),
                                          DropdownMenuItem(value: 'tipo_asc', child: Text(isEs ? 'Por tipo' : 'By type')),
                                        ],
                                        onChanged: (v) {
                                          if (v != null) setState(() => _orden = v);
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Divider(height: 1, color: theme.borderColor),
                        const SizedBox(height: 18),

                        if (filtered.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
                            decoration: BoxDecoration(
                              color: theme.cardSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: theme.borderColor),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: theme.primaryContainer,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(Icons.biotech_outlined, size: 26, color: theme.onPrimaryContainer),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  isEs
                                      ? 'No hay exámenes ni estudios médicos para mostrar.'
                                      : 'No medical exams or studies to display.',
                                  textAlign: TextAlign.center,
                                  style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                ),
                                if (widget.puedeSubir && _examenes.isEmpty) ...[
                                  const SizedBox(height: 16),
                                  ElevatedButton.icon(
                                    onPressed: _subirNuevoExamen,
                                    icon: Icon(Icons.upload_file_outlined, size: 18, color: theme.onPrimary),
                                    label: Text(
                                      isEs ? 'Subir primer examen' : 'Upload first exam',
                                      style: theme.labelLg.copyWith(color: theme.onPrimary),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: theme.primary,
                                      foregroundColor: theme.onPrimary,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else
                          Column(
                            children: filtered.map((ex) {
                              final fmt = (ex.formato ?? '').toLowerCase();
                              final esPdf = fmt == 'pdf' || (ex.archivoUrl?.toLowerCase().contains('.pdf') ?? false);
                              final esImagen = fmt == 'imagen';

                              IconData leadingIcon = Icons.biotech_outlined;
                              Color leadingBg = theme.secondaryContainer;
                              Color leadingFg = theme.onSecondaryContainer;
                              if (esPdf) {
                                leadingIcon = Icons.picture_as_pdf_outlined;
                                leadingBg = theme.errorContainer;
                                leadingFg = theme.onErrorContainer;
                              } else if (esImagen) {
                                leadingIcon = Icons.image_outlined;
                                leadingBg = theme.primaryContainer;
                                leadingFg = theme.onPrimaryContainer;
                              } else if (fmt == 'dicom' || fmt == 'electro_datos') {
                                leadingIcon = Icons.monitor_heart_outlined;
                                leadingBg = theme.infoContainer;
                                leadingFg = theme.onInfoContainer;
                              }

                              final esRevisado = ex.estado == 'revisado';
                              final fechaTexto = ex.fechaEstudio?.toString().split(' ').first ??
                                  ex.createdAt.toString().split(' ').first;
                              final correoFam = ex.getField<String>('correo_familiar') ?? '';
                              final compartido = ex.getField<bool>('compartir_con_paciente') ?? true;

                              return Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: theme.cardSurface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: theme.borderColor),
                                ),
                                child: InkWell(
                                  onTap: () {
                                    MedicalExamViewerDialog.show(
                                      context,
                                      examen: ex,
                                      paciente: widget.nombrePaciente != null
                                          ? UsuariosRow({'id': widget.idPaciente, 'nombre': widget.nombrePaciente})
                                          : null,
                                      onActualizado: _cargarExamenes,
                                      puedeMarcarRevisado: false,
                                    );
                                  },
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 48,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              color: leadingBg,
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Icon(leadingIcon, color: leadingFg, size: 22),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  children: [
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: esRevisado ? theme.successContainer : theme.infoContainer,
                                                        borderRadius: BorderRadius.circular(9999),
                                                      ),
                                                      child: Text(
                                                        esRevisado
                                                            ? (isEs ? 'Validado' : 'Reviewed')
                                                            : (isEs ? 'Disponible' : 'Available'),
                                                        style: theme.labelSm.copyWith(
                                                          fontSize: 11,
                                                          color: esRevisado
                                                              ? theme.onSuccessContainer
                                                              : theme.onInfoContainer,
                                                        ),
                                                      ),
                                                    ),
                                                    if (!compartido)
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                                        decoration: BoxDecoration(
                                                          color: theme.errorContainer,
                                                          borderRadius: BorderRadius.circular(9999),
                                                        ),
                                                        child: Text(
                                                          isEs ? 'Privado' : 'Private',
                                                          style: theme.labelSm.copyWith(
                                                            fontSize: 11,
                                                            color: theme.onErrorContainer,
                                                          ),
                                                        ),
                                                      ),
                                                    if (correoFam.isNotEmpty)
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                                        decoration: BoxDecoration(
                                                          color: theme.secondaryContainer,
                                                          borderRadius: BorderRadius.circular(9999),
                                                        ),
                                                        child: Text(
                                                          '${isEs ? "Familiar" : "Relative"}: $correoFam',
                                                          style: theme.labelSm.copyWith(
                                                            fontSize: 11,
                                                            color: theme.onSecondaryContainer,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  ex.titulo ?? (isEs ? 'Estudio Médico' : 'Medical Study'),
                                                  style: theme.titleMd,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${ex.tipoExamen ?? (isEs ? "Estudio" : "Study")} · $fechaTexto',
                                                  style: theme.bodySm.copyWith(
                                                    fontFeatures: const [FontFeature.tabularFigures()],
                                                  ),
                                                ),
                                                if ((ex.hallazgos ?? '').trim().isNotEmpty) ...[
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    ex.hallazgos!.trim(),
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: theme.bodySm.copyWith(color: theme.primaryText),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Divider(height: 1, color: theme.borderColor),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        alignment: WrapAlignment.end,
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          if (widget.puedeSubir) ...[
                                            OutlinedButton.icon(
                                              onPressed: () => _editarExamen(ex),
                                              icon: Icon(Icons.edit_outlined, size: 15, color: theme.secondaryText),
                                              label: Text(
                                                isEs ? 'Editar' : 'Edit',
                                                style: theme.labelMd.copyWith(color: theme.primaryText),
                                              ),
                                              style: OutlinedButton.styleFrom(
                                                side: BorderSide(color: theme.borderColor),
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                              ),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: () => _eliminarExamen(ex),
                                              icon: Icon(Icons.delete_outline_rounded, size: 15, color: theme.error),
                                              label: Text(
                                                isEs ? 'Eliminar' : 'Delete',
                                                style: theme.labelMd.copyWith(color: theme.error),
                                              ),
                                              style: OutlinedButton.styleFrom(
                                                side: BorderSide(color: theme.error.withValues(alpha: 0.35)),
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                              ),
                                            ),
                                          ],
                                          OutlinedButton.icon(
                                            onPressed: () {
                                              if (ex.archivoUrl != null) _abrirDescargarExamen(ex.archivoUrl!);
                                            },
                                            icon: Icon(Icons.download_outlined, size: 16, color: theme.primary),
                                            label: Text(
                                              isEs ? 'Descargar' : 'Download',
                                              style: theme.labelMd.copyWith(color: theme.primary),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              side: BorderSide(color: theme.borderColor),
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                            ),
                                          ),
                                          ElevatedButton.icon(
                                            onPressed: () {
                                              MedicalExamViewerDialog.show(
                                                context,
                                                examen: ex,
                                                paciente: widget.nombrePaciente != null
                                                    ? UsuariosRow({'id': widget.idPaciente, 'nombre': widget.nombrePaciente})
                                                    : null,
                                                onActualizado: _cargarExamenes,
                                                puedeMarcarRevisado: false,
                                              );
                                            },
                                            icon: Icon(Icons.visibility_outlined, size: 16, color: theme.onPrimary),
                                            label: Text(
                                              isEs ? 'Ver resultado' : 'View result',
                                              style: theme.labelMd.copyWith(color: theme.onPrimary),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: theme.primary,
                                              foregroundColor: theme.onPrimary,
                                              elevation: 0,
                                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
