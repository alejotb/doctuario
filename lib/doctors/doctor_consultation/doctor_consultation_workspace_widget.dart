import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/i18n_service.dart';
import 'components/consultation_active_tab.dart';
import 'components/consultation_history_tab.dart';

/// Pantalla dedicada / Espacio de Trabajo para la Consulta Médica Activa.
/// Permite al médico atender al paciente sin distracciones ni tener que navegar
/// al perfil completo, manteniendo dos pestañas: Consulta Actual e Historial.
class DoctorConsultationWorkspaceWidget extends StatefulWidget {
  final String idDoctor;
  final CitasRow cita;
  final UsuariosRow? paciente;
  final VoidCallback onConsultaFinalizada;

  const DoctorConsultationWorkspaceWidget({
    super.key,
    required this.idDoctor,
    required this.cita,
    required this.paciente,
    required this.onConsultaFinalizada,
  });

  static Future<void> open(
    BuildContext context, {
    required String idDoctor,
    required CitasRow cita,
    required UsuariosRow? paciente,
    required VoidCallback onConsultaFinalizada,
  }) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => DoctorConsultationWorkspaceWidget(
          idDoctor: idDoctor,
          cita: cita,
          paciente: paciente,
          onConsultaFinalizada: onConsultaFinalizada,
        ),
      ),
    );
  }

  @override
  State<DoctorConsultationWorkspaceWidget> createState() =>
      _DoctorConsultationWorkspaceWidgetState();
}

class _DoctorConsultationWorkspaceWidgetState
    extends State<DoctorConsultationWorkspaceWidget>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _obtenerNombrePaciente(bool isEs) {
    if (widget.paciente?.nombre != null &&
        widget.paciente!.nombre!.trim().isNotEmpty) {
      return widget.paciente!.nombre!.trim();
    }
    return isEs ? 'Paciente en Consulta' : 'Patient in Consultation';
  }

  String _obtenerDetallesPaciente(bool isEs) {
    final List<String> detalles = [];
    if (widget.paciente?.cedula != null &&
        widget.paciente!.cedula!.trim().isNotEmpty) {
      detalles.add('${isEs ? "C.I" : "ID"}: ${widget.paciente!.cedula!.trim()}');
    }
    if (widget.paciente?.telefono != null &&
        widget.paciente!.telefono!.trim().isNotEmpty) {
      detalles.add('${isEs ? "Tlf" : "Tel"}: ${widget.paciente!.telefono!.trim()}');
    }
    if (widget.paciente?.ciudadOrigen != null &&
        widget.paciente!.ciudadOrigen!.trim().isNotEmpty) {
      detalles.add(widget.paciente!.ciudadOrigen!.trim());
    }
    return detalles.isNotEmpty
        ? detalles.join(' • ')
        : (isEs ? 'Expediente ambulatorio' : 'Outpatient record');
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final esBorrador = widget.cita.data['es_borrador'] == true ||
        widget.cita.estado == 'en_consulta';
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final statusAccent = esBorrador ? const Color(0xFFD97706) : const Color(0xFF16A34A);
    final statusFg = esBorrador
        ? (theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309))
        : (theme.isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D));

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: AppBar(
        backgroundColor: theme.secondaryBackground,
        foregroundColor: theme.primaryText,
        elevation: 1,
        titleSpacing: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: theme.primaryText),
          tooltip: isEs ? 'Volver a la agenda' : 'Back to schedule',
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                isEs
                    ? 'Borrador conservado. Puedes volver a reanudar la consulta en cualquier momento.'
                    : 'Draft saved. You can resume this consultation anytime.',
              ),
              duration: const Duration(seconds: 2),
            ));
            Navigator.pop(context);
            widget.onConsultaFinalizada();
          },
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.22 : 0.14),
              child: Text(
                _obtenerNombrePaciente(isEs).isNotEmpty
                    ? _obtenerNombrePaciente(isEs)[0].toUpperCase()
                    : 'P',
                style: TextStyle(
                  color: accentBlue,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _obtenerNombrePaciente(isEs),
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.mooli(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: theme.primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusAccent.withValues(alpha: theme.isDark ? 0.22 : 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          esBorrador
                              ? (isEs ? 'Borrador Activo' : 'Active Draft')
                              : (isEs ? 'En Atención' : 'In Progress'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: statusFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    _obtenerDetallesPaciente(isEs),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Builder(
            builder: (ctx) {
              final isCompact = MediaQuery.of(ctx).size.width < 600;
              final label = isEs ? 'Auto-guardado activo' : 'Auto-save active';
              return Tooltip(
                message: label,
                child: Container(
                  margin: EdgeInsets.only(right: isCompact ? 10 : 14),
                  padding: EdgeInsets.symmetric(horizontal: isCompact ? 8 : 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.surfaceTint,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_done_rounded,
                          size: 15, color: Color(0xFF10B981)),
                      if (!isCompact) ...[
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: theme.secondaryText,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: accentBlue,
          unselectedLabelColor: theme.secondaryText,
          indicatorColor: accentBlue,
          indicatorWeight: 3,
          labelStyle:
              GoogleFonts.mooli(fontSize: 13, fontWeight: FontWeight.bold),
          unselectedLabelStyle:
              GoogleFonts.mooli(fontSize: 13, fontWeight: FontWeight.normal),
          tabs: [
            Tab(
              icon: const Icon(Icons.medical_services_rounded, size: 18),
              text: isEs ? '1. Consulta Actual' : '1. Current Consultation',
            ),
            Tab(
              icon: const Icon(Icons.history_rounded, size: 18),
              text: isEs ? '2. Historial & Estudios' : '2. History & Studies',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          ConsultationActiveTab(
            idDoctor: widget.idDoctor,
            cita: widget.cita,
            paciente: widget.paciente,
            onConsultaFinalizada: () {
              Navigator.pop(context);
              widget.onConsultaFinalizada();
            },
          ),
          ConsultationHistoryTab(
            idDoctor: widget.idDoctor,
            idPaciente: widget.cita.idPaciente,
            paciente: widget.paciente,
          ),
        ],
      ),
    );
  }
}
