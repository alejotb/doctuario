import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import '/backend/supabase/supabase.dart';
import 'backend/firebase/firebase_config.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'services/i18n_service.dart';
import 'main.dart';
import 'index.dart';

/// Punto de entrada exclusivo para la Plataforma de Pacientes de MediConnect.
/// Compilación y ejecución:
/// flutter run -t lib/main_patient.dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoRouter.optionURLReflectsImperativeAPIs = true;
  usePathUrlStrategy();

  await initFirebase();
  await SupaFlow.initialize();
  await FlutterFlowTheme.initialize();
  await I18nService.instance.init();

  runApp(const MyApp(
    appTitle: 'Doctuario - Pacientes',
    initialLoggedInWidget: _buildPatientNavBar,
  ));
}

Widget _buildPatientNavBar(BuildContext context) => const PatientNavBar();

/// Barra de navegación principal enfocada exclusivamente en el paciente.
class PatientNavBar extends StatefulWidget {
  const PatientNavBar({
    super.key,
    this.initialPage,
    this.page,
  });

  final String? initialPage;
  final Widget? page;

  @override
  State<PatientNavBar> createState() => _PatientNavBarState();
}

class _PatientNavBarState extends State<PatientNavBar> {
  String _currentPageName = 'Home';
  Widget? _currentPage;

  @override
  void initState() {
    super.initState();
    _currentPageName = widget.initialPage ?? _currentPageName;
    _currentPage = widget.page;
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final currentUserId = SupaFlow.client.auth.currentUser?.id ?? '';

    final tabs = {
      'Home': const HomeWidget(),
      'DoctorsList': const DoctorsListWidget(),
      'MyAppointment': const MyAppointmentWidget(),
      'MyResults': PatientExamsWidget(idPaciente: currentUserId),
      'MyAccount': const MyAccountWidget(),
    };

    final currentIndex = tabs.keys.toList().indexOf(_currentPageName);
    final indexValido = currentIndex >= 0 ? currentIndex : 0;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      body: _currentPage ?? tabs.values.toList()[indexValido],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: indexValido,
        onTap: (i) => safeSetState(() {
          _currentPage = null;
          _currentPageName = tabs.keys.toList()[i];
        }),
        backgroundColor: theme.secondaryBackground,
        selectedItemColor:
            theme.isDark ? const Color(0xFF2DD4BF) : const Color(0xFF00796B),
        unselectedItemColor: theme.secondaryText,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home_outlined),
            activeIcon: const Icon(Icons.home),
            label: isEs ? 'Inicio' : 'Home',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.search),
            activeIcon: const Icon(Icons.person_search),
            label: isEs ? 'Doctores' : 'Doctors',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.calendar_month_outlined),
            activeIcon: const Icon(Icons.calendar_month),
            label: isEs ? 'Mis Citas' : 'Appointments',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            activeIcon: const Icon(Icons.picture_as_pdf),
            label: isEs ? 'Exámenes' : 'Exams',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person_outline),
            activeIcon: const Icon(Icons.person),
            label: isEs ? 'Mi Cuenta' : 'Account',
          ),
        ],
      ),
    );
  }
}
