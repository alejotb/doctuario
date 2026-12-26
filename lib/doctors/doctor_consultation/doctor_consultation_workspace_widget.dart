import 'package:flutter/material.dart';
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
    return isEs ? 'Paciente en consulta' : 'Patient in consultation';
  }

  String _obtenerDetallesPaciente(bool isEs) {
    final List<String> detalles = [];
    if (widget.paciente?.cedula != null &&
        widget.paciente!.cedula!.trim().isNotEmpty) {
      detalles.add('${isEs ? "C.I." : "ID"}: ${widget.paciente!.cedula!.trim()}');
    }
    if (widget.paciente?.telefono != null &&
        widget.paciente!.telefono!.trim().isNotEmpty) {
      detalles.add(widget.paciente!.telefono!.trim());
    }
    if (widget.paciente?.ciudadOrigen != null &&
        widget.paciente!.ciudadOrigen!.trim().isNotEmpty) {
      detalles.add(widget.paciente!.ciudadOrigen!.trim());
    }
    return detalles.isNotEmpty
        ? detalles.join(' · ')
        : (isEs ? 'Expediente ambulatorio' : 'Outpatient record');
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final esBorrador = widget.cita.data['es_borrador'] == true ||
        widget.cita.estado == 'en_consulta';

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: AppBar(
        backgroundColor: theme.cardSurface,
        foregroundColor: theme.primaryText,
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: theme.primaryText),
          tooltip: isEs ? 'Volver a la agenda' : 'Back to schedule',
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                isEs
                    ? 'Borrador conservado. Puedes reanudar esta consulta en cualquier momento.'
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
              backgroundColor: theme.primaryContainer,
              child: Text(
                _obtenerNombrePaciente(isEs).isNotEmpty
                    ? _obtenerNombrePaciente(isEs)[0].toUpperCase()
                    : 'P',
                style: theme.labelLg.copyWith(color: theme.onPrimaryContainer),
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
                          style: theme.titleMd,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: esBorrador
                              ? theme.warningContainer
                              : theme.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          esBorrador
                              ? (isEs ? 'En consulta' : 'Active draft')
                              : (isEs ? 'En atención' : 'In progress'),
                          style: theme.labelSm.copyWith(
                            fontSize: 10.5,
                            color: esBorrador
                                ? theme.onWarningContainer
                                : theme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    _obtenerDetallesPaciente(isEs),
                    overflow: TextOverflow.ellipsis,
                    style: theme.bodySm.copyWith(
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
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
                  margin: EdgeInsets.only(right: isCompact ? 10 : 16),
                  padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 8 : 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: theme.successContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_done_outlined,
                          size: 15, color: theme.onSuccessContainer),
                      if (!isCompact) ...[
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: theme.labelSm
                              .copyWith(color: theme.onSuccessContainer),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(49),
          child: Column(
            children: [
              Divider(height: 1, color: theme.borderColor),
              TabBar(
                controller: _tabController,
                labelColor: theme.primary,
                unselectedLabelColor: theme.secondaryText,
                indicatorColor: theme.primary,
                indicatorWeight: 2.5,
                dividerColor: theme.borderColor,
                labelStyle: theme.labelLg,
                unselectedLabelStyle:
                    theme.labelLg.copyWith(fontWeight: FontWeight.w500),
                tabs: [
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.medical_services_outlined, size: 17),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isEs ? 'Consulta actual' : 'Current consultation',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.history_rounded, size: 17),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isEs ? 'Historial y estudios' : 'History & studies',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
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
