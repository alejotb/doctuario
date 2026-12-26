import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/i18n_service.dart';
import '/services/shared_exam_link_service.dart';
import '/doctors/components/pdf_embed_stub.dart'
    if (dart.library.html) '/doctors/components/pdf_embed_web.dart';

/// Página pública para abrir un examen médico compartido mediante enlace seguro.
/// Valida vigencia, límite de aperturas, revocación instantánea y PIN opcional (SHA-256).
class SharedExamAccessWidget extends StatefulWidget {
  final String token;

  const SharedExamAccessWidget({
    super.key,
    required this.token,
  });

  static String routeName = 'SharedExamAccess';
  static String routePath = '/examen-compartido';

  @override
  State<SharedExamAccessWidget> createState() => _SharedExamAccessWidgetState();
}

class _SharedExamAccessWidgetState extends State<SharedExamAccessWidget> {
  final TextEditingController _pinCtrl = TextEditingController();
  bool _loading = true;
  bool _unlocking = false;
  SharedExamAccessResult? _result;

  @override
  void initState() {
    super.initState();
    _inspeccionar();
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _inspeccionar() async {
    setState(() => _loading = true);
    if (widget.token.trim().isEmpty) {
      setState(() {
        _loading = false;
        _result = const SharedExamAccessResult(
          status: 'not_found',
          requiresPin: false,
          tituloExamen: 'Estudio clínico',
          tipoExamen: 'General',
          errorMessage: 'El enlace no contiene un token válido.',
        );
      });
      return;
    }
    final res = await SharedExamLinkService.instance
        .inspeccionarEnlacePublico(widget.token.trim());
    if (mounted) {
      setState(() {
        _result = res;
        _loading = false;
      });
    }
  }

  Future<void> _desbloquear() async {
    if (_result?.requiresPin == true && _pinCtrl.text.trim().length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: FlutterFlowTheme.of(context).error,
          content: const Text('Ingresa el PIN de seguridad (4 a 6 dígitos).'),
        ),
      );
      return;
    }
    setState(() => _unlocking = true);
    final res = await SharedExamLinkService.instance.desbloquearEnlacePublico(
      token: widget.token.trim(),
      pin: _pinCtrl.text.trim(),
    );
    if (mounted) {
      setState(() {
        _result = res;
        _unlocking = false;
      });
    }
  }

  bool get _esImagen {
    final url = (_result?.signedUrl ?? '').toLowerCase();
    final fmt = (_result?.formato ?? '').toLowerCase();
    if (fmt == 'imagen') return true;
    return url.contains('.jpg') ||
        url.contains('.jpeg') ||
        url.contains('.png') ||
        url.contains('.webp') ||
        url.contains('.gif');
  }

  bool get _esPdf {
    final url = (_result?.signedUrl ?? '').toLowerCase();
    final fmt = (_result?.formato ?? '').toLowerCase();
    if (fmt == 'pdf') return true;
    return url.contains('.pdf');
  }

  Future<void> _abrirExterno() async {
    final url = _result?.signedUrl;
    if (url == null || url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardSurface,
            border: Border(bottom: BorderSide(color: theme.borderColor)),
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/images/doctuario_logo.png',
                          width: 32,
                          height: 32,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('Doctuario', style: theme.headlineMd),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: theme.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isEs ? 'Acceso Seguro' : 'Secure Access',
                          style: theme.labelSm
                              .copyWith(color: theme.onSecondaryContainer),
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => context.goNamed('Home'),
                        icon: Icon(Icons.home_outlined,
                            size: 17, color: theme.secondaryText),
                        label: Text(
                          isEs ? 'Ir a Doctuario' : 'Go to Doctuario',
                          style: theme.labelMd
                              .copyWith(color: theme.secondaryText),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: _result?.status == 'unlocked' ? 920 : 480,
              ),
              child: _loading
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 64),
                      child: Center(
                        child: CircularProgressIndicator(color: theme.primary),
                      ),
                    )
                  : _buildStateCard(theme, isEs),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStateCard(FlutterFlowTheme theme, bool isEs) {
    final r = _result;
    if (r == null) return const SizedBox.shrink();

    // Estado desbloqueado: mostrar estudio médico
    if (r.status == 'unlocked') {
      final expStr = r.expiraEn != null
          ? DateFormat('dd/MM/yyyy HH:mm').format(r.expiraEn!.toLocal())
          : '';
      final restantes = (r.maxAperturas - r.aperturasActuales).clamp(0, 999);
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: theme.successContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isEs ? 'Estudio verificado' : 'Verified study',
                            style: theme.labelSm
                                .copyWith(color: theme.onSuccessContainer),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: theme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isEs
                                ? 'Aperturas restantes: $restantes/${r.maxAperturas}'
                                : 'Remaining opens: $restantes/${r.maxAperturas}',
                            style: theme.labelSm.copyWith(
                              color: theme.onPrimaryContainer,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(r.tituloExamen, style: theme.headlineMd),
                    Text(
                      '${r.tipoExamen}${r.fechaEstudio != null ? " · ${r.fechaEstudio}" : ""}${expStr.isNotEmpty ? " · Válido hasta $expStr" : ""}',
                      style: theme.bodySm.copyWith(color: theme.secondaryText),
                    ),
                  ],
                ),
                if (r.signedUrl != null && r.signedUrl!.isNotEmpty)
                  ElevatedButton.icon(
                    onPressed: _abrirExterno,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      isEs ? 'Abrir / Descargar' : 'Open / Download',
                      style: theme.labelLg.copyWith(color: theme.onPrimary),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.infoContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.timer_outlined,
                      size: 16, color: theme.onInfoContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isEs
                          ? 'Por seguridad, este visor temporal caduca automáticamente en 5 minutos. Este acceso quedó registrado en la auditoría.'
                          : 'For security, this temporary view expires automatically in 5 minutes. This access has been logged.',
                      style: theme.bodySm.copyWith(color: theme.onInfoContainer),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (r.signedUrl != null && r.signedUrl!.isNotEmpty) ...[
              if (_esPdf)
                buildEmbeddedPdfViewer(
                  pdfUrl: r.signedUrl!,
                  onOpenExternal: _abrirExterno,
                  height: 520,
                )
              else if (_esImagen)
                Container(
                  height: 480,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.5,
                    child: Center(
                      child: Image.network(r.signedUrl!, fit: BoxFit.contain),
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: theme.surfaceVariant.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.description_outlined,
                          size: 44, color: theme.primary),
                      const SizedBox(height: 10),
                      Text(
                        isEs
                            ? 'Archivo clínico listo para descarga segura.'
                            : 'Clinical file ready for secure download.',
                        style: theme.titleMd,
                      ),
                    ],
                  ),
                ),
            ],
            if (r.hallazgos != null && r.hallazgos!.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.primaryBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEs ? 'Hallazgos / Observaciones' : 'Findings / Notes',
                      style: theme.labelLg,
                    ),
                    const SizedBox(height: 6),
                    Text(r.hallazgos!.trim(), style: theme.bodyMd),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Estados bloqueados / inactivos
    final isBlocked = ['revoked', 'expired', 'exhausted', 'pin_locked', 'not_found', 'error']
        .contains(r.status);

    if (isBlocked) {
      IconData icon;
      String title;
      String desc;
      switch (r.status) {
        case 'revoked':
          icon = Icons.block_rounded;
          title = isEs ? 'Enlace revocado' : 'Link revoked';
          desc = isEs
              ? 'El médico o paciente revocó este enlace de acceso. Solicita uno nuevo si todavía necesitas consultar el estudio.'
              : 'This link was revoked by the doctor or patient.';
          break;
        case 'expired':
          icon = Icons.timer_off_outlined;
          title = isEs ? 'Enlace expirado' : 'Link expired';
          desc = isEs
              ? 'La fecha límite de vigencia de este enlace ha caducado.'
              : 'This link has passed its expiration date.';
          break;
        case 'exhausted':
          icon = Icons.visibility_off_outlined;
          title = isEs ? 'Límite de aperturas alcanzado' : 'View limit reached';
          desc = isEs
              ? 'Este enlace ya alcanzó el máximo de aperturas permitidas (${r.maxAperturas}).'
              : 'This link has reached its maximum allowed views (${r.maxAperturas}).';
          break;
        case 'pin_locked':
          icon = Icons.gpp_bad_outlined;
          title = isEs ? 'Enlace bloqueado por seguridad' : 'Link locked for security';
          desc = isEs
              ? 'Se superó el máximo de intentos fallidos de PIN. Solicita un nuevo enlace seguro.'
              : 'Too many failed PIN attempts. Request a new secure link.';
          break;
        default:
          icon = Icons.link_off_rounded;
          title = isEs ? 'Enlace no disponible' : 'Link unavailable';
          desc = r.errorMessage ??
              (isEs
                  ? 'No encontramos un estudio asociado a este enlace.'
                  : 'No study was found for this link.');
      }

      return Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: theme.errorContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: theme.onErrorContainer),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: theme.headlineMd),
            const SizedBox(height: 8),
            Text(
              desc,
              textAlign: TextAlign.center,
              style: theme.bodyMd.copyWith(color: theme.secondaryText),
            ),
          ],
        ),
      );
    }

    // Estado activo o esperando PIN
    final expStr = r.expiraEn != null
        ? DateFormat('dd/MM/yyyy HH:mm').format(r.expiraEn!.toLocal())
        : '';
    final restantes = (r.maxAperturas - r.aperturasActuales).clamp(0, 999);

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: theme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                r.requiresPin ? Icons.lock_outline_rounded : Icons.biotech_outlined,
                color: theme.onPrimaryContainer,
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            r.tituloExamen,
            textAlign: TextAlign.center,
            style: theme.headlineMd,
          ),
          const SizedBox(height: 4),
          Text(
            '${r.tipoExamen}${r.fechaEstudio != null ? " · ${r.fechaEstudio}" : ""}',
            textAlign: TextAlign.center,
            style: theme.bodySm.copyWith(color: theme.secondaryText),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.surfaceVariant.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.borderColor),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(isEs ? 'Aperturas disponibles' : 'Remaining opens',
                        style: theme.labelSm.copyWith(color: theme.secondaryText)),
                    Text(
                      '$restantes / ${r.maxAperturas}',
                      style: theme.labelMd.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (expStr.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(isEs ? 'Vigente hasta' : 'Valid until',
                          style: theme.labelSm.copyWith(color: theme.secondaryText)),
                      Text(
                        expStr,
                        style: theme.labelMd.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
                if (r.etiquetaDestinatario != null &&
                    r.etiquetaDestinatario!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(isEs ? 'Destinatario' : 'Recipient',
                          style: theme.labelSm.copyWith(color: theme.secondaryText)),
                      Flexible(
                        child: Text(
                          r.etiquetaDestinatario!.trim(),
                          overflow: TextOverflow.ellipsis,
                          style: theme.labelMd,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (r.requiresPin) ...[
            const SizedBox(height: 18),
            Text(
              isEs
                  ? 'Este estudio está protegido con PIN de seguridad:'
                  : 'This study is protected with a security PIN:',
              style: theme.labelMd,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              obscureText: true,
              textAlign: TextAlign.center,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onSubmitted: (_) => _desbloquear(),
              style: theme.headlineMd.copyWith(
                letterSpacing: 8,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                counterText: '',
                hintText: '••••',
                filled: true,
                fillColor: theme.primaryBackground,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: theme.borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: theme.borderColor),
                ),
              ),
            ),
          ],
          if (r.errorMessage != null && r.errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                r.intentosRestantes != null
                    ? '${r.errorMessage} (${isEs ? "Intentos restantes" : "Attempts left"}: ${r.intentosRestantes})'
                    : r.errorMessage!,
                textAlign: TextAlign.center,
                style: theme.bodySm.copyWith(color: theme.onErrorContainer),
              ),
            ),
          ],
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: _unlocking ? null : _desbloquear,
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.primary,
              foregroundColor: theme.onPrimary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            icon: _unlocking
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: theme.onPrimary),
                  )
                : Icon(
                    r.requiresPin
                        ? Icons.lock_open_rounded
                        : Icons.visibility_outlined,
                    size: 19,
                  ),
            label: Text(
              isEs ? 'Desbloquear y ver estudio' : 'Unlock & view study',
              style: theme.labelLg.copyWith(color: theme.onPrimary),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isEs
                ? 'Cada apertura queda registrada en el historial de auditoría del paciente y su médico.'
                : 'Every view is recorded in the patient and doctor audit log.',
            textAlign: TextAlign.center,
            style: theme.bodySm.copyWith(fontSize: 11.5, color: theme.secondaryText),
          ),
        ],
      ),
    );
  }
}
