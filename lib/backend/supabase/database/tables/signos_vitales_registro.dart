import '../database.dart';

class SignosVitalesRegistroTable
    extends SupabaseTable<SignosVitalesRegistroRow> {
  @override
  String get tableName => 'signos_vitales_registro';

  @override
  SignosVitalesRegistroRow createRow(Map<String, dynamic> data) =>
      SignosVitalesRegistroRow(data);
}

class SignosVitalesRegistroRow extends SupabaseDataRow {
  SignosVitalesRegistroRow(super.data);

  @override
  SupabaseTable get table => SignosVitalesRegistroTable();

  String get id => getField<String>('id')!;
  set id(String value) => setField<String>('id', value);

  String get idPaciente => getField<String>('id_paciente')!;
  set idPaciente(String value) => setField<String>('id_paciente', value);

  String get idDoctor => getField<String>('id_doctor')!;
  set idDoctor(String value) => setField<String>('id_doctor', value);

  String? get idCita => getField<String>('id_cita');
  set idCita(String? value) => setField<String>('id_cita', value);

  String? get registradoPor => getField<String>('registrado_por');
  set registradoPor(String? value) => setField<String>('registrado_por', value);

  DateTime get fechaRegistro =>
      getField<DateTime>('fecha_registro') ??
      getField<DateTime>('created_at') ??
      DateTime.now();
  set fechaRegistro(DateTime value) =>
      setField<DateTime>('fecha_registro', value);

  String? get pa => getField<String>('pa');
  set pa(String? value) => setField<String>('pa', value);

  String? get fc => getField<String>('fc');
  set fc(String? value) => setField<String>('fc', value);

  String? get fr => getField<String>('fr');
  set fr(String? value) => setField<String>('fr', value);

  String? get temp => getField<String>('temp');
  set temp(String? value) => setField<String>('temp', value);

  String? get spo2 => getField<String>('spo2');
  set spo2(String? value) => setField<String>('spo2', value);

  String? get peso => getField<String>('peso');
  set peso(String? value) => setField<String>('peso', value);

  String? get talla => getField<String>('talla');
  set talla(String? value) => setField<String>('talla', value);

  String? get imc => getField<String>('imc');
  set imc(String? value) => setField<String>('imc', value);

  String? get glucemia => getField<String>('glucemia');
  set glucemia(String? value) => setField<String>('glucemia', value);

  String? get medicamentoONota => getField<String>('medicamento_o_nota');
  set medicamentoONota(String? value) =>
      setField<String>('medicamento_o_nota', value);

  DateTime get createdAt =>
      getField<DateTime>('created_at') ?? DateTime.now();
  set createdAt(DateTime value) => setField<DateTime>('created_at', value);
}
