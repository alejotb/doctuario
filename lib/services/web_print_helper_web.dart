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
  required String pacienteNombre,
  String? pacienteIdentificacion,
  required String fechaStr,
  String? validoHastaStr,
  String? folioStr,
  required String cuerpoTexto,
  bool esMediaHoja = false,
}) async {
  final pageSize = esMediaHoja ? 'A5 portrait' : 'A4 portrait';
  final logoHtml = (logoUrl != null && logoUrl.trim().isNotEmpty)
      ? '<img src="${_escapeHtml(logoUrl.trim())}" alt="Logo" style="width:68px;height:68px;object-fit:cover;border-radius:8px;border:1px solid #cbd5e1;" />'
      : '<div style="width:68px;height:68px;border-radius:8px;background:#e0f2fe;border:1px solid #bae6fd;display:flex;align-items:center;justify-content:center;color:#0284c7;font-weight:bold;font-size:24px;">+</div>';

  final bodyHtml = _escapeHtml(cuerpoTexto).replaceAll('\n', '<br/>');
  final hasValidez = validoHastaStr != null && validoHastaStr.trim().isNotEmpty;

  final docHtml = '''
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="utf-8" />
  <title>${_escapeHtml(tituloDocumento)}</title>
  <style>
    @page { size: $pageSize; margin: ${esMediaHoja ? '12mm' : '18mm'}; }
    * { box-sizing: border-box; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif; }
    body { margin: 0; color: #0f172a; font-size: ${esMediaHoja ? '11.5px' : '13px'}; line-height: 1.5; }
    .header { display: flex; justify-content: space-between; align-items: flex-start; border-bottom: 2px solid #0284c7; padding-bottom: 12px; margin-bottom: 14px; }
    .doc-brand { display: flex; gap: 12px; align-items: flex-start; }
    .doc-name { font-size: ${esMediaHoja ? '15px' : '18px'}; font-weight: 700; color: #0f172a; margin: 0; }
    .doc-spec { font-size: 12px; font-weight: 600; color: #0284c7; margin: 2px 0; }
    .doc-meta { font-size: 10.5px; color: #475569; margin: 1px 0; }
    .folio { text-align: right; font-size: 10.5px; color: #64748b; }
    .valid-pill { display: inline-block; margin-top: 4px; background: #fef3c7; color: #92400e; border: 1px solid #fcd34d; border-radius: 5px; padding: 2px 7px; font-size: 10px; font-weight: 700; }
    .title-badge { text-align: center; margin: 10px 0 14px; }
    .title-badge span { display: inline-block; background: #e0f2fe; color: #0369a1; font-weight: 700; letter-spacing: 0.8px; padding: 5px 14px; border-radius: 6px; font-size: 12.5px; text-transform: uppercase; }
    .patient-box { background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 10px 12px; margin-bottom: 14px; display: flex; justify-content: space-between; gap: 12px; }
    .content-box { min-height: ${esMediaHoja ? '140px' : '260px'}; padding: 8px 4px; }
    .footer { margin-top: 32px; border-top: 1px solid #cbd5e1; padding-top: 14px; display: flex; justify-content: space-between; align-items: flex-end; }
    .signature { text-align: center; min-width: 190px; }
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
        ${(doctorColegiatura != null && doctorColegiatura.trim().isNotEmpty) ? '<p class="doc-meta">M.P.P.S / Colegiatura: ${_escapeHtml(doctorColegiatura.trim())}</p>' : ''}
        ${(doctorClinica != null && doctorClinica.trim().isNotEmpty) ? '<p class="doc-meta">${_escapeHtml(doctorClinica.trim())}</p>' : ''}
      </div>
    </div>
    <div class="folio">
      ${(folioStr != null && folioStr.isNotEmpty) ? '<div><strong>Folio:</strong> ${_escapeHtml(folioStr)}</div>' : ''}
      <div><strong>Emisión:</strong> ${_escapeHtml(fechaStr)}</div>
      ${hasValidez ? '<div class="valid-pill">Válido hasta: ${_escapeHtml(validoHastaStr.trim())}</div>' : ''}
    </div>
  </div>
  <div class="title-badge"><span>${_escapeHtml(tituloDocumento)}</span></div>
  <div class="patient-box">
    <div><strong>Paciente:</strong> ${_escapeHtml(pacienteNombre)}</div>
    ${(pacienteIdentificacion != null && pacienteIdentificacion.trim().isNotEmpty) ? '<div><strong>C.I. / ID:</strong> ${_escapeHtml(pacienteIdentificacion.trim())}</div>' : ''}
  </div>
  <div class="content-box">$bodyHtml</div>
  <div class="footer">
    <div style="font-size:10px;color:#64748b;">
      Documento médico emitido electrónicamente${hasValidez ? ' • Vigencia hasta: ${_escapeHtml(validoHastaStr.trim())}' : ''}
    </div>
    <div class="signature">
      <div class="signature-line">${_escapeHtml(doctorNombre)}</div>
      <div style="font-size:10px;color:#64748b;">Firma y Sello</div>
    </div>
  </div>
  <script>
    window.onload = function() {
      setTimeout(function() {
        window.focus();
        window.print();
      }, 200);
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
