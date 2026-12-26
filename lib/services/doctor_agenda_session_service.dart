import 'package:shared_preferences/shared_preferences.dart';

/// Persiste localmente la selección activa del médico (cita/paciente, fecha y modo de vista)
/// para evitar que el paciente seleccionado se reinicie al recargar datos o cambiar de pestaña.
class DoctorAgendaSessionService {
  DoctorAgendaSessionService._();
  static final DoctorAgendaSessionService instance = DoctorAgendaSessionService._();

  final Map<String, String?> _selectedCitaByDoctor = {};
  final Map<String, DateTime?> _selectedDateByDoctor = {};
  final Map<String, bool?> _preferListViewByDoctor = {};

  String _citaKey(String idDoctor) => 'doctuario_agenda_cita_$idDoctor';
  String _dateKey(String idDoctor) => 'doctuario_agenda_date_$idDoctor';
  String _listKey(String idDoctor) => 'doctuario_agenda_list_$idDoctor';

  String? getCachedCitaId(String idDoctor) => _selectedCitaByDoctor[idDoctor];
  DateTime? getCachedDate(String idDoctor) => _selectedDateByDoctor[idDoctor];
  bool getCachedPreferListView(String idDoctor) => _preferListViewByDoctor[idDoctor] ?? false;

  Future<void> hydrate(String idDoctor) async {
    if (idDoctor.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _selectedCitaByDoctor[idDoctor] ??= prefs.getString(_citaKey(idDoctor));
      if (_selectedDateByDoctor[idDoctor] == null) {
        final rawDate = prefs.getString(_dateKey(idDoctor));
        if (rawDate != null && rawDate.isNotEmpty) {
          _selectedDateByDoctor[idDoctor] = DateTime.tryParse(rawDate);
        }
      }
      _preferListViewByDoctor[idDoctor] ??= prefs.getBool(_listKey(idDoctor));
    } catch (_) {}
  }

  Future<void> saveSelectedCita(String idDoctor, String? idCita) async {
    if (idDoctor.isEmpty) return;
    _selectedCitaByDoctor[idDoctor] = idCita;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (idCita == null || idCita.isEmpty) {
        await prefs.remove(_citaKey(idDoctor));
      } else {
        await prefs.setString(_citaKey(idDoctor), idCita);
      }
    } catch (_) {}
  }

  Future<void> saveSelectedDate(String idDoctor, DateTime date) async {
    if (idDoctor.isEmpty) return;
    final clean = DateTime(date.year, date.month, date.day);
    _selectedDateByDoctor[idDoctor] = clean;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_dateKey(idDoctor), clean.toIso8601String());
    } catch (_) {}
  }

  Future<void> savePreferListView(String idDoctor, bool isList) async {
    if (idDoctor.isEmpty) return;
    _preferListViewByDoctor[idDoctor] = isList;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_listKey(idDoctor), isList);
    } catch (_) {}
  }
}
