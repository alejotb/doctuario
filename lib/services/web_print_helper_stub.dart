Future<void> printHtmlDocument({
  required String tituloDocumento,
  required String doctorNombre,
  String? doctorEspecialidad,
  String? doctorColegiatura,
  String? doctorClinica,
  String? logoUrl,
  required String pacienteNombre,
  String? pacienteIdentificacion,
  required String fechaStr,
  String? validoHastaStr,
  String? folioStr,
  required String cuerpoTexto,
  bool esMediaHoja = false,
}) async {
  // No-op on non-web platforms
}
