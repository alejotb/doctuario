// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;

String _escapeHtml(String input) {
  return const HtmlEscape().convert(input);
}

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
  final pageSize = esMediaHoja ? 'A5 portrait' : 'A4 portrait';
  final logoHtml = !mostrarLogo
      ? ''
      : ((logoUrl != null && logoUrl.trim().isNotEmpty)
          ? '<img src="${_escapeHtml(logoUrl.trim())}" alt="Logo" style="width:68px;height:68px;object-fit:contain;border-radius:8px;border:1px solid #cbd5e1;background:#fff;padding:2px;" />'
          : '<div style="width:60px;height:60px;border-radius:8px;background:#e0f2fe;border:1px solid #bae6fd;display:flex;align-items:center;justify-content:center;color:#0284c7;font-weight:bold;font-size:22px;">+</div>');

  final hasValidez = validoHastaStr != null && validoHastaStr.trim().isNotEmpty;

  String contentHtml;
  if (bloques != null && bloques.isNotEmpty) {
    final buf = StringBuffer();
    for (final b in bloques) {
      final tit = (b['titulo'] ?? '').trim();
      final cont = (b['contenido'] ?? '').trim();
      if (cont.isEmpty) continue;
      buf.write('''
        <div class="doc-block">
          ${tit.isNotEmpty ? '<div class="doc-block-title">${_escapeHtml(tit)}</div>' : ''}
          <div class="doc-block-body">${_escapeHtml(cont).replaceAll('\n', '<br/>')}</div>
        </div>
      ''');
    }
    contentHtml = buf.toString();
  } else {
    contentHtml = '<div class="narrative-body">${_escapeHtml(cuerpoTexto).replaceAll('\n', '<br/>')}</div>';
  }

  final firmaImgHtml = (mostrarFirma && firmaUrl != null && firmaUrl.trim().isNotEmpty)
      ? '<img src="${_escapeHtml(firmaUrl.trim())}" alt="Firma" style="max-height:56px;max-width:170px;object-fit:contain;display:block;margin:0 auto 4px;" />'
      : '';
  final selloImgHtml = (mostrarSello && selloUrl != null && selloUrl.trim().isNotEmpty)
      ? '<img src="${_escapeHtml(selloUrl.trim())}" alt="Sello" style="max-height:66px;max-width:96px;object-fit:contain;opacity:0.9;" />'
      : '';

  final footerNote = (piePersonalizado != null && piePersonalizado.trim().isNotEmpty)
      ? _escapeHtml(piePersonalizado.trim())
      : 'Documento médico emitido electrónicamente${hasValidez ? ' • Vigencia hasta: ${_escapeHtml(validoHastaStr.trim())}' : ''}';

  final docHtml = '''
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="utf-8" />
  <title>${_escapeHtml(tituloDocumento)}</title>
  <style>
    @page { size: $pageSize; margin: ${esMediaHoja ? '11mm' : '16mm'}; }
    * { box-sizing: border-box; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif; }
    body { margin: 0; color: #0f172a; font-size: ${esMediaHoja ? '11px' : '12.8px'}; line-height: 1.5; }
    .header { display: flex; justify-content: space-between; align-items: flex-start; border-bottom: 2px solid #0369a1; padding-bottom: 10px; margin-bottom: 12px; }
    .doc-brand { display: flex; gap: 12px; align-items: flex-start; }
    .doc-name { font-size: ${esMediaHoja ? '14.5px' : '17.5px'}; font-weight: 700; color: #0f172a; margin: 0; }
    .doc-spec { font-size: 11.5px; font-weight: 600; color: #0369a1; margin: 2px 0; }
    .doc-meta { font-size: 10.5px; color: #475569; margin: 1px 0; }
    .folio { text-align: right; font-size: 10.5px; color: #64748b; }
    .valid-pill { display: inline-block; margin-top: 4px; background: #fef3c7; color: #92400e; border: 1px solid #fcd34d; border-radius: 5px; padding: 2px 7px; font-size: 10px; font-weight: 700; }
    .title-badge { text-align: center; margin: 8px 0 12px; }
    .title-badge span { display: inline-block; background: #e7f2ff; color: #003352; font-weight: 700; letter-spacing: 0.7px; padding: 5px 14px; border-radius: 6px; font-size: 12px; text-transform: uppercase; }
    .patient-box { background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 9px 12px; margin-bottom: 12px; display: flex; justify-content: space-between; gap: 12px; flex-wrap: wrap; }
    .content-box { min-height: ${esMediaHoja ? '130px' : '250px'}; padding: 4px 0; }
    .doc-block { border: 1px solid #e2e8f0; border-radius: 8px; padding: 9px 12px; margin-bottom: 10px; background: #ffffff; page-break-inside: avoid; }
    .doc-block-title { font-size: 10.5px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.5px; color: #0369a1; margin-bottom: 4px; }
    .doc-block-body { color: #0f172a; white-space: pre-wrap; }
    .narrative-body { color: #0f172a; padding: 6px 4px; white-space: pre-wrap; }
    .footer { margin-top: 26px; border-top: 1px solid #cbd5e1; padding-top: 12px; display: flex; justify-content: space-between; align-items: flex-end; gap: 16px; }
    .sig-cluster { display: flex; align-items: flex-end; gap: 14px; }
    .signature { text-align: center; min-width: 175px; }
    .signature-line { border-top: 1px solid #334155; padding-top: 4px; font-size: 11px; font-weight: 600; }
  </style>
</head>
<body>
  <div class="header">
    <div class="doc-brand">
      $logoHtml
      <div>
        <p class="doc-name">${_escapeHtml(doctorNombre)}</p>
        ${(doctorEspecialidad != null && doctorEspecialidad.trim().isNotEmpty) ? '<p class="doc-spec">${_escapeHtml(doctorEspecialidad.trim())}</p>' : ''}
        ${(mostrarColegiatura && doctorColegiatura != null && doctorColegiatura.trim().isNotEmpty) ? '<p class="doc-meta">M.P.P.S / Colegiatura: ${_escapeHtml(doctorColegiatura.trim())}</p>' : ''}
        ${(mostrarClinica && doctorClinica != null && doctorClinica.trim().isNotEmpty) ? '<p class="doc-meta">${_escapeHtml(doctorClinica.trim())}</p>' : ''}
      </div>
    </div>
    <div class="folio">
      ${(folioStr != null && folioStr.isNotEmpty) ? '<div><strong>Folio:</strong> ${_escapeHtml(folioStr)}</div>' : ''}
      <div><strong>Emisión:</strong> ${_escapeHtml(fechaStr)}</div>
      ${hasValidez ? '<div class="valid-pill">Válido hasta: ${_escapeHtml(validoHastaStr.trim())}</div>' : ''}
    </div>
  </div>
  <div class="title-badge"><span>${_escapeHtml(tituloDocumento)}</span></div>
  ${mostrarDatosPaciente ? '''
  <div class="patient-box">
    <div><strong>Paciente:</strong> ${_escapeHtml(pacienteNombre)}</div>
    ${(pacienteIdentificacion != null && pacienteIdentificacion.trim().isNotEmpty) ? '<div><strong>C.I. / ID:</strong> ${_escapeHtml(pacienteIdentificacion.trim())}</div>' : ''}
  </div>
  ''' : ''}
  <div class="content-box">$contentHtml</div>
  <div class="footer">
    <div style="font-size:10px;color:#64748b;max-width:55%;">$footerNote</div>
    <div class="sig-cluster">
      $selloImgHtml
      ${mostrarFirma ? '''
      <div class="signature">
        $firmaImgHtml
        <div class="signature-line">${_escapeHtml(doctorNombre)}</div>
        <div style="font-size:10px;color:#64748b;">Firma y Sello Profesional</div>
      </div>
      ''' : ''}
    </div>
  </div>
  <script>
    window.onload = function() {
      setTimeout(function() {
        window.focus();
        window.print();
      }, 280);
    };
  </script>
</body>
</html>
''';

  final iframe = html.IFrameElement()
    ..style.position = 'fixed'
    ..style.right = '0'
    ..style.bottom = '0'
    ..style.width = '0'
    ..style.height = '0'
    ..style.border = '0'
    ..srcdoc = docHtml;

  html.document.body?.append(iframe);
  await Future.delayed(const Duration(seconds: 3));
  iframe.remove();
}

/// Abre o imprime directamente un archivo original (PDF o imagen) SIN hallazgos médicos adjuntos.
Future<void> printRawExternalFile({
  required String url,
  required bool isPdf,
  String? title,
}) async {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return;

  if (isPdf) {
    // Abrir el PDF original en una pestaña dedicada para usar el visor/impresora nativa del navegador
    html.window.open(trimmed, '_blank');
    return;
  }

  // Imagen clínica original limpia sin hallazgos añadidos
  final docHtml = '''
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="utf-8" />
  <title>${_escapeHtml(title ?? 'Estudio Médico')}</title>
  <style>
    @page { size: A4 portrait; margin: 8mm; }
    body { margin: 0; display: flex; align-items: center; justify-content: center; min-height: 98vh; background: #fff; }
    img { max-width: 100%; max-height: 96vh; object-fit: contain; }
  </style>
</head>
<body>
  <img src="${_escapeHtml(trimmed)}" alt="${_escapeHtml(title ?? 'Estudio')}" />
  <script>
    window.onload = function() {
      setTimeout(function() { window.focus(); window.print(); }, 300);
    };
  </script>
</body>
</html>
''';

  final iframe = html.IFrameElement()
    ..style.position = 'fixed'
    ..style.right = '0'
    ..style.bottom = '0'
    ..style.width = '0'
    ..style.height = '0'
    ..style.border = '0'
    ..srcdoc = docHtml;

  html.document.body?.append(iframe);
  await Future.delayed(const Duration(seconds: 3));
  iframe.remove();
}
