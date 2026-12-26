Future<void> printHtmlDocument({
  required String tituloDocumento,
  required String doctorNombre,
  String? doctorEspecialidad,
  String? doctorColegiatura,
  String? doctorClinica,
  String? logoUrl,
  String? firmaUrl,
  String? selloUrl,
  String? piePersonalizado,
  required String pacienteNombre,
  String? pacienteIdentificacion,
  required String fechaStr,
  String? validoHastaStr,
  String? folioStr,
  required String cuerpoTexto,
  List<Map<String, String>>? bloques,
  bool esMediaHoja = false,
  bool mostrarLogo = true,
  bool mostrarColegiatura = true,
  bool mostrarClinica = true,
  bool mostrarDatosPaciente = true,
  bool mostrarFirma = true,
  bool mostrarSello = true,
}) async {
  // No-op on non-web platforms
}

Future<void> printRawExternalFile({
  required String url,
  required bool isPdf,
  String? title,
}) async {
  // No-op on non-web platforms
}
