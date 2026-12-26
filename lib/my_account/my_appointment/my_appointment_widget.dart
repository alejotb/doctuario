import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/index.dart';
import '/services/citas_service.dart';
import '/services/i18n_service.dart';
import '/appointments/request_appointment/request_appointment_widget.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'my_appointment_model.dart';
export 'my_appointment_model.dart';

class MyAppointmentWidget extends StatefulWidget {
  const MyAppointmentWidget({super.key});

  static String routeName = 'MyAppointment';
  static String routePath = '/myAppointment';

  @override
  State<MyAppointmentWidget> createState() => _MyAppointmentWidgetState();
}

class _MyAppointmentWidgetState extends State<MyAppointmentWidget>
    with TickerProviderStateMixin {
  late MyAppointmentModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();

  List<AppointmentItem> _citas = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => MyAppointmentModel());
    _model.tabBarController = TabController(
      vsync: this,
      length: 3,
      initialIndex: 0,
    )..addListener(() => safeSetState(() {}));

    _cargarCitas();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _cargarCitas() async {
    setState(() => _isLoading = true);
    final isEs = I18nService.instance.isSpanish;
    final list = await CitasService.instance.getMyAppointments(isSpanish: isEs);
    if (mounted) {
      setState(() {
        _citas = list;
        _isLoading = false;
      });
    }
  }

  void _volverAPedirCita(AppointmentItem cita) {
    if (cita.doctorId.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RequestAppointmentWidget(
          idDoctor: cita.doctorId,
          nombreDoctor: cita.doctorName,
        ),
      ),
    ).then((_) => _cargarCitas());
  }

  @override
  Widget build(BuildContext context) {
    final isEs = context.isEs;
    final theme = FlutterFlowTheme.of(context);
    final now = DateTime.now();
    final inicioDeHoy = DateTime(now.year, now.month, now.day);

    final proximas = _citas.where((c) {
      final st = CitaEstadoHelper.normalizar(c.status);
      return !c.dateTime.isBefore(inicioDeHoy) &&
          !CitaEstadoHelper.esInactiva(st);
    }).toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    final pasadas = _citas.where((c) {
      final st = CitaEstadoHelper.normalizar(c.status);
      if (CitaEstadoHelper.esCanceladaORechazada(st)) return false;
      return c.dateTime.isBefore(inicioDeHoy) ||
          CitaEstadoHelper.esFinalizada(st) ||
          CitaEstadoHelper.esAusente(st);
    }).toList();

    final canceladas = _citas.where((c) {
      return CitaEstadoHelper.esCanceladaORechazada(c.status);
    }).toList();

    return Scaffold(
      key: scaffoldKey,
      backgroundColor: theme.primaryBackground,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: theme.primaryText),
          onPressed: () => context.safePop(),
        ),
        title: Text(
          isEs ? 'Mis Citas' : 'My Appointments',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            fontSize: 19,
            color: theme.primaryText,
          ),
        ),
        backgroundColor: theme.secondaryBackground,
        elevation: 0.5,
      ),
      body: Column(
        children: [
          Container(
            color: theme.secondaryBackground,
            child: TabBar(
              controller: _model.tabBarController,
              labelColor: theme.primary,
              unselectedLabelColor: theme.secondaryText,
              indicatorColor: theme.primary,
              labelStyle: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
              tabs: [
                Tab(text: isEs ? 'Próximas (${proximas.length})' : 'Upcoming (${proximas.length})'),
                Tab(text: isEs ? 'Pasadas (${pasadas.length})' : 'Past (${pasadas.length})'),
                Tab(text: isEs ? 'Canceladas (${canceladas.length})' : 'Cancelled (${canceladas.length})'),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _model.tabBarController,
                    children: [
                      _buildListaCitas(proximas, isEs, theme, esProxima: true),
                      _buildListaCitas(pasadas, isEs, theme, esProxima: false),
                      _buildListaCitas(canceladas, isEs, theme, esProxima: false),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildListaCitas(
    List<AppointmentItem> lista,
    bool isEs,
    FlutterFlowTheme theme, {
    required bool esProxima,
  }) {
    if (lista.isEmpty) {
      return RefreshIndicator(
        onRefresh: _cargarCitas,
        child: ListView(
          children: [
            const SizedBox(height: 80),
            Icon(Icons.event_note_rounded, size: 56, color: theme.secondaryText),
            const SizedBox(height: 12),
            Center(
              child: Text(
                isEs ? 'No hay citas en esta sección.' : 'No appointments in this section.',
                style: GoogleFonts.plusJakartaSans(fontSize: 14, color: theme.secondaryText),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargarCitas,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: lista.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (ctx, idx) {
          final c = lista[idx];
          final st = CitaEstadoHelper.normalizar(c.status);
          final esNoAsistio = CitaEstadoHelper.esAusente(st);
          final esAtendida = CitaEstadoHelper.esFinalizada(st);
          final esCancelada = CitaEstadoHelper.esCanceladaORechazada(st);

          Color badgeColor = theme.onPrimaryContainer;
          Color badgeBg = theme.primaryContainer;
          String badgeLabel = isEs ? 'Programada' : 'Scheduled';

          if (esNoAsistio) {
            badgeColor = theme.onErrorContainer;
            badgeBg = theme.errorContainer;
            badgeLabel = isEs ? 'Ausente' : 'Missed';
          } else if (esAtendida) {
            badgeColor = theme.onSuccessContainer;
            badgeBg = theme.successContainer;
            badgeLabel = isEs ? 'Atendida' : 'Completed';
          } else if (esCancelada) {
            badgeColor = theme.onErrorContainer;
            badgeBg = theme.errorContainer;
            badgeLabel = isEs ? 'Cancelada' : 'Cancelled';
          } else if (st == 'solicitada' || st == 'por_confirmar') {
            badgeColor = theme.onWarningContainer;
            badgeBg = theme.warningContainer;
            badgeLabel = isEs ? 'Por confirmar' : 'Pending';
          } else if (st == 'en_espera') {
            badgeColor = theme.onSecondaryContainer;
            badgeBg = theme.secondaryContainer;
            badgeLabel = isEs ? 'En sala de espera' : 'Waiting room';
          } else if (st == 'en_consulta') {
            badgeColor = theme.onPrimaryContainer;
            badgeBg = theme.primaryContainer;
            badgeLabel = isEs ? 'En consulta' : 'In consultation';
          } else if (st == 'confirmada') {
            badgeColor = theme.onSecondaryContainer;
            badgeBg = theme.secondaryContainer;
            badgeLabel = isEs ? 'Confirmada' : 'Confirmed';
          }

          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.secondaryBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: theme.primaryContainer,
                      backgroundImage: (c.doctorPhoto != null && c.doctorPhoto!.isNotEmpty)
                          ? NetworkImage(c.doctorPhoto!)
                          : null,
                      child: (c.doctorPhoto == null || c.doctorPhoto!.isEmpty)
                          ? Icon(Icons.person, color: theme.onPrimaryContainer)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.doctorName,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: theme.primaryText,
                            ),
                          ),
                          Text(
                            c.consultationType,
                            style: TextStyle(fontSize: 12.5, color: theme.secondaryText),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: badgeColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.calendar_today_rounded, size: 14, color: theme.secondaryText),
                    const SizedBox(width: 6),
                    Text(
                      '${c.formattedDate} • ${c.formattedTime}',
                      style: TextStyle(fontSize: 12.5, color: theme.primaryText, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                if (!esProxima && c.doctorId.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _volverAPedirCita(c),
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: Text(isEs ? 'Volver a pedir cita' : 'Book again'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.primary,
                        side: BorderSide(color: theme.primary),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
