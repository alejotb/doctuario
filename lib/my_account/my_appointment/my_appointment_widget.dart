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
    final isEs = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final now = DateTime.now();
    final inicioDeHoy = DateTime(now.year, now.month, now.day);

    final proximas = _citas.where((c) {
      final st = c.status.toLowerCase().trim();
      return !c.dateTime.isBefore(inicioDeHoy) &&
          st != 'cancelada' &&
          st != 'rechazada' &&
          st != 'atendida' &&
          st != 'no_asistio';
    }).toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    final pasadas = _citas.where((c) {
      final st = c.status.toLowerCase().trim();
      if (st == 'cancelada' || st == 'rechazada') return false;
      return c.dateTime.isBefore(inicioDeHoy) ||
          st == 'atendida' ||
          st == 'no_asistio';
    }).toList();

    final canceladas = _citas.where((c) {
      final st = c.status.toLowerCase().trim();
      return st == 'cancelada' || st == 'rechazada';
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
          style: GoogleFonts.mooli(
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
              labelStyle: GoogleFonts.mooli(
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
            Icon(Icons.event_note_rounded, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Center(
              child: Text(
                isEs ? 'No hay citas en esta sección.' : 'No appointments in this section.',
                style: GoogleFonts.mooli(fontSize: 14, color: Colors.grey.shade600),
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
          final st = c.status.toLowerCase().trim();
          final esNoAsistio = st == 'no_asistio';
          final esAtendida = st == 'atendida';
          final esCancelada = st == 'cancelada' || st == 'rechazada';

          Color badgeColor = const Color(0xFF0284C7);
          Color badgeBg = const Color(0xFFE0F2FE);
          String badgeLabel = isEs ? 'Programada' : 'Scheduled';

          if (esNoAsistio) {
            badgeColor = const Color(0xFFC2410C);
            badgeBg = const Color(0xFFFFEDD5);
            badgeLabel = isEs ? 'No asistió' : 'Missed';
          } else if (esAtendida) {
            badgeColor = const Color(0xFF15803D);
            badgeBg = const Color(0xFFDCFCE7);
            badgeLabel = isEs ? 'Atendida' : 'Completed';
          } else if (esCancelada) {
            badgeColor = const Color(0xFFB91C1C);
            badgeBg = const Color(0xFFFEE2E2);
            badgeLabel = isEs ? 'Cancelada' : 'Cancelled';
          } else if (st == 'solicitada') {
            badgeColor = const Color(0xFFB45309);
            badgeBg = const Color(0xFFFEF3C7);
            badgeLabel = isEs ? 'Por confirmar' : 'Pending';
          } else if (st == 'confirmada') {
            badgeColor = const Color(0xFF0F766E);
            badgeBg = const Color(0xFFCCFBF1);
            badgeLabel = isEs ? 'Confirmada' : 'Confirmed';
          }

          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.secondaryBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.alternate),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: const Color(0xFFE0F2FE),
                      backgroundImage: (c.doctorPhoto != null && c.doctorPhoto!.isNotEmpty)
                          ? NetworkImage(c.doctorPhoto!)
                          : null,
                      child: (c.doctorPhoto == null || c.doctorPhoto!.isEmpty)
                          ? const Icon(Icons.person, color: Color(0xFF0284C7))
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.doctorName,
                            style: GoogleFonts.mooli(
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
