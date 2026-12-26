import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/i18n_service.dart';
import '/services/shared_exam_link_service.dart';

/// Modal completo de compartición segura de exámenes médicos:
/// - Pestaña 1: Crear enlace controlado (vigencia corta, límite de aperturas, PIN opcional 4-6 dígitos).
/// - Pestaña 2: Enlaces emitidos, revocación instantánea y bitácora de auditoría de accesos.
class SharedExamLinksDialog extends StatefulWidget {
  final ExamenesMedicosRow examen;

  const SharedExamLinksDialog({
    super.key,
    required this.examen,
  });

  static Future<void> show(
    BuildContext context, {
    required ExamenesMedicosRow examen,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => SharedExamLinksDialog(examen: examen),
    );
  }

  @override
  State<SharedExamLinksDialog> createState() => _SharedExamLinksDialogState();
}

class _SharedExamLinksDialogState extends State<SharedExamLinksDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final TextEditingController _pinCtrl = TextEditingController();
  final TextEditingController _etiquetaCtrl = TextEditingController();

  int _duracionHoras = 72; // 72h recomendado
  int _maxAperturas = 3; // 3 vistas recomendado
  bool _usarPin = true;
  bool _creando = false;
  SharedExamLink? _ultimoEnlaceCreado;
  String? _ultimoPinPlano;

  bool _cargandoLista = true;
  List<SharedExamLink> _enlaces = [];
  String? _errorLista;
  final Map<String, List<SharedExamAuditEvent>> _auditorias = {};
  final Set<String> _cargandoAudit = {};
  final Set<String> _expandidos = {};

  static const _opcionesDuracion = [
    {'label': '12 horas', 'hours': 12},
    {'label': '24 horas (1 día)', 'hours': 24},
    {'label': '48 horas (2 días)', 'hours': 48},
    {'label': '72 horas (Recomendado)', 'hours': 72},
    {'label': '7 días (Máx. sugerido)', 'hours': 168},
  ];

  static const _opcionesAperturas = [1, 3, 5, 10];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _pinCtrl.text = SharedExamLinkService.generateRandomPin(digits: 4);
    _cargarEnlaces();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _pinCtrl.dispose();
    _etiquetaCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarEnlaces() async {
    setState(() {
      _cargandoLista = true;
      _errorLista = null;
    });
    try {
      final list = await SharedExamLinkService.instance
          .listarEnlacesDeExamen(widget.examen.id);
      if (mounted) {
        setState(() {
          _enlaces = list;
          _cargandoLista = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorLista =
              'Activa la migración SQL de Fase 6 en Supabase para gestionar enlaces con PIN y auditoría.';
          _cargandoLista = false;
        });
      }
    }
  }

  Future<void> _cargarAuditoria(String idEnlace) async {
    if (_cargandoAudit.contains(idEnlace)) return;
    setState(() => _cargandoAudit.add(idEnlace));
    try {
      final events =
          await SharedExamLinkService.instance.listarAuditoriaDeEnlace(idEnlace);
      if (mounted) {
        setState(() {
          _auditorias[idEnlace] = events;
          _cargandoAudit.remove(idEnlace);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _cargandoAudit.remove(idEnlace));
    }
  }

  Future<void> _generarEnlace() async {
    final pin = _usarPin ? _pinCtrl.text.trim() : null;
    if (_usarPin && (pin == null || !RegExp(r'^[0-9]{4,6}$').hasMatch(pin))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: FlutterFlowTheme.of(context).error,
          content: const Text('El PIN debe tener entre 4 y 6 dígitos numéricos.'),
        ),
      );
      return;
    }

    setState(() => _creando = true);
    try {
      final link = await SharedExamLinkService.instance.crearEnlaceSeguro(
        idExamen: widget.examen.id,
        idPaciente: widget.examen.idPaciente ?? '',
        duracionHoras: _duracionHoras,
        maxAperturas: _maxAperturas,
        pinOpcional: pin,
        etiquetaDestinatario: _etiquetaCtrl.text.trim(),
      );
      final url = link.buildShareUrl();
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) {
        setState(() {
          _ultimoEnlaceCreado = link;
          _ultimoPinPlano = pin;
          _creando = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: FlutterFlowTheme.of(context).secondary,
            content: Text(
              pin != null
                  ? 'Enlace seguro copiado. Recuerda enviar el PIN en un mensaje separado.'
                  : 'Enlace seguro copiado al portapapeles.',
            ),
          ),
        );
        _cargarEnlaces();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _creando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: FlutterFlowTheme.of(context).error,
            content: Text('No se pudo crear el enlace: $e'),
          ),
        );
      }
    }
  }

  Future<void> _revocar(SharedExamLink link) async {
    try {
      await SharedExamLinkService.instance.revocarEnlace(
        idEnlace: link.id,
        idExamen: widget.examen.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: FlutterFlowTheme.of(context).error,
            content: const Text('Enlace revocado instantáneamente.'),
          ),
        );
        await _cargarEnlaces();
        if (_expandidos.contains(link.id)) {
          _cargarAuditoria(link.id);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: FlutterFlowTheme.of(context).error,
            content: Text('Error al revocar enlace: $e'),
          ),
        );
      }
    }
  }

  (String, Color, Color) _badgeEstado(String estado, FlutterFlowTheme theme, bool isEs) {
    switch (estado) {
      case 'activo':
        return (isEs ? 'Activo' : 'Active', theme.successContainer, theme.onSuccessContainer);
      case 'revocado':
        return (isEs ? 'Revocado' : 'Revoked', theme.errorContainer, theme.onErrorContainer);
      case 'expirado':
        return (isEs ? 'Expirado' : 'Expired', theme.surfaceVariant, theme.secondaryText);
      case 'agotado':
        return (isEs ? 'Agotado' : 'Exhausted', theme.warningContainer, theme.onWarningContainer);
      case 'bloqueado_pin':
        return (isEs ? 'Bloqueado (PIN)' : 'PIN Locked', theme.errorContainer, theme.onErrorContainer);
      default:
        return (estado, theme.surfaceVariant, theme.secondaryText);
    }
  }

  String _labelEvento(String ev, bool isEs) {
    switch (ev) {
      case 'creado':
        return isEs ? 'Enlace creado' : 'Link created';
      case 'acceso_exitoso':
        return isEs ? 'Apertura autorizada' : 'Authorized view';
      case 'pin_incorrecto':
        return isEs ? 'Intento de PIN incorrecto' : 'Wrong PIN attempt';
      case 'bloqueado_pin':
        return isEs ? 'Bloqueado por intentos de PIN' : 'Locked due to PIN failures';
      case 'bloqueado_limite':
        return isEs ? 'Rechazado (límite alcanzado)' : 'Denied (limit reached)';
      case 'expirado':
        return isEs ? 'Rechazado (expirado)' : 'Denied (expired)';
      case 'revocado':
        return isEs ? 'Rechazado (revocado)' : 'Denied (revoked)';
      case 'revocado_manual':
        return isEs ? 'Revocado manualmente' : 'Manually revoked';
      default:
        return ev;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final activosCount = _enlaces.where((e) => e.estaActivo).length;

    return Dialog(
      backgroundColor: theme.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Cabecera
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: theme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.enhanced_encryption_outlined,
                        color: theme.onPrimaryContainer, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEs ? 'Compartir examen con seguridad' : 'Share exam securely',
                          style: theme.titleMd,
                        ),
                        Text(
                          widget.examen.titulo ?? (isEs ? 'Estudio clínico' : 'Clinical study'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.bodySm.copyWith(color: theme.secondaryText),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: theme.secondaryText),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Pestañas
            Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: theme.borderColor)),
              ),
              child: TabBar(
                controller: _tabCtrl,
                labelColor: theme.primary,
                unselectedLabelColor: theme.secondaryText,
                indicatorColor: theme.primary,
                labelStyle: theme.labelLg,
                tabs: [
                  Tab(text: isEs ? 'Crear enlace' : 'Create link'),
                  Tab(
                    text: isEs
                        ? 'Activos y auditoría ($activosCount)'
                        : 'Active & audit ($activosCount)',
                  ),
                ],
              ),
            ),

            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildCreateTab(theme, isEs),
                  _buildManageTab(theme, isEs),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateTab(FlutterFlowTheme theme, bool isEs) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.infoContainer.withValues(alpha: theme.isDark ? 0.35 : 0.7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, size: 18, color: theme.onInfoContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isEs
                        ? 'Para médicos dentro de Doctuario no hace falta enlace externo. Usa esta opción solo para enviar el estudio a un especialista externo o familiar.'
                        : 'Doctors inside Doctuario already have RLS access. Use this only for external specialists or relatives.',
                    style: theme.bodySm.copyWith(color: theme.onInfoContainer),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Vigencia y Límite de aperturas
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _duracionHoras,
                  dropdownColor: theme.cardSurface,
                  style: theme.bodyMd,
                  decoration: InputDecoration(
                    labelText: isEs ? 'Vigencia' : 'Expiration',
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
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: _opcionesDuracion
                      .map((o) => DropdownMenuItem<int>(
                            value: o['hours'] as int,
                            child: Text(o['label'] as String, style: theme.bodySm),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _duracionHoras = v);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _maxAperturas,
                  dropdownColor: theme.cardSurface,
                  style: theme.bodyMd,
                  decoration: InputDecoration(
                    labelText: isEs ? 'Límite de aperturas' : 'Max views',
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
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: _opcionesAperturas
                      .map((n) => DropdownMenuItem<int>(
                            value: n,
                            child: Text(
                              isEs
                                  ? '$n ${n == 1 ? "apertura" : "aperturas"}'
                                  : '$n ${n == 1 ? "view" : "views"}',
                              style: theme.bodySm,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _maxAperturas = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _etiquetaCtrl,
            style: theme.bodyMd,
            decoration: InputDecoration(
              labelText: isEs
                  ? 'Destinatario / Nota (opcional)'
                  : 'Recipient / Note (optional)',
              hintText: isEs ? 'Ej: Dr. Cardiólogo externo' : 'Ex: External specialist',
              prefixIcon: Icon(Icons.person_outline, size: 19, color: theme.secondaryText),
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
          const SizedBox(height: 14),

          // Bloque PIN opcional
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.surfaceVariant.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEs ? 'Proteger con PIN (4–6 dígitos)' : 'Protect with PIN (4–6 digits)',
                            style: theme.labelLg,
                          ),
                          Text(
                            isEs
                                ? 'Bloqueo automático tras 5 intentos fallidos'
                                : 'Auto-locks after 5 failed attempts',
                            style: theme.bodySm.copyWith(color: theme.secondaryText),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _usarPin,
                      activeTrackColor: theme.primary,
                      onChanged: (v) => setState(() => _usarPin = v),
                    ),
                  ],
                ),
                if (_usarPin) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pinCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: theme.titleMd.copyWith(
                            letterSpacing: 4,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            labelText: 'PIN',
                            filled: true,
                            fillColor: theme.cardSurface,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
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
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _pinCtrl.text =
                                SharedExamLinkService.generateRandomPin(digits: 4);
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.primary,
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.casino_outlined, size: 17),
                        label: Text(isEs ? 'Generar' : 'Generate'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _creando ? null : _generarEnlace,
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.primary,
              foregroundColor: theme.onPrimary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: _creando
                ? SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: theme.onPrimary),
                  )
                : const Icon(Icons.link_rounded, size: 19),
            label: Text(
              isEs ? 'Generar y copiar enlace seguro' : 'Generate & copy secure link',
              style: theme.labelLg.copyWith(color: theme.onPrimary),
            ),
          ),

          if (_ultimoEnlaceCreado != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.successContainer,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.success.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded,
                          size: 18, color: theme.onSuccessContainer),
                      const SizedBox(width: 6),
                      Text(
                        isEs ? 'Enlace seguro listo' : 'Secure link ready',
                        style: theme.labelLg.copyWith(color: theme.onSuccessContainer),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    _ultimoEnlaceCreado!.buildShareUrl(),
                    style: theme.bodySm.copyWith(color: theme.onSuccessContainer),
                  ),
                  if (_ultimoPinPlano != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          'PIN: $_ultimoPinPlano',
                          style: theme.titleMd.copyWith(
                            color: theme.onSuccessContainer,
                            letterSpacing: 3,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(
                                text:
                                    'PIN de acceso para el estudio "${widget.examen.titulo ?? "Examen"}": $_ultimoPinPlano',
                              ),
                            );
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: theme.secondary,
                                  content: const Text('PIN copiado para enviar por separado.'),
                                ),
                              );
                            }
                          },
                          icon: Icon(Icons.copy_rounded,
                              size: 15, color: theme.onSuccessContainer),
                          label: Text(
                            isEs ? 'Copiar PIN aparte' : 'Copy PIN separately',
                            style: theme.labelMd
                                .copyWith(color: theme.onSuccessContainer),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildManageTab(FlutterFlowTheme theme, bool isEs) {
    if (_cargandoLista) {
      return Center(child: CircularProgressIndicator(color: theme.primary));
    }
    if (_errorLista != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _errorLista!,
            textAlign: TextAlign.center,
            style: theme.bodyMd.copyWith(color: theme.secondaryText),
          ),
        ),
      );
    }
    if (_enlaces.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.link_off_rounded, size: 42, color: theme.secondaryText),
              const SizedBox(height: 10),
              Text(
                isEs
                    ? 'Aún no has creado enlaces externos para este examen.'
                    : 'No external links created for this study yet.',
                textAlign: TextAlign.center,
                style: theme.bodyMd.copyWith(color: theme.secondaryText),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _enlaces.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) {
        final link = _enlaces[i];
        final estado = link.estadoCalculado;
        final (labelEst, bgEst, fgEst) = _badgeEstado(estado, theme, isEs);
        final expStr =
            DateFormat('dd/MM/yyyy HH:mm').format(link.expiraEn.toLocal());
        final expanded = _expandidos.contains(link.id);
        final events = _auditorias[link.id] ?? const [];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.primaryBackground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: bgEst,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(labelEst,
                        style: theme.labelSm.copyWith(color: fgEst, fontSize: 11)),
                  ),
                  const SizedBox(width: 8),
                  if (link.hasPin)
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: theme.primaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock_outline,
                              size: 11, color: theme.onPrimaryContainer),
                          const SizedBox(width: 3),
                          Text('PIN',
                              style: theme.labelSm.copyWith(
                                  color: theme.onPrimaryContainer, fontSize: 10.5)),
                        ],
                      ),
                    ),
                  const Spacer(),
                  Text(
                    '${link.aperturasActuales}/${link.maxAperturas} ${isEs ? "vistas" : "views"}',
                    style: theme.labelMd.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (link.etiquetaDestinatario != null &&
                  link.etiquetaDestinatario!.trim().isNotEmpty)
                Text(link.etiquetaDestinatario!.trim(), style: theme.labelLg),
              Text(
                '${isEs ? "Vigente hasta" : "Expires"}: $expStr',
                style: theme.bodySm.copyWith(
                  color: theme.secondaryText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (link.estaActivo) ...[
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: link.buildShareUrl()));
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: theme.secondary,
                              content: const Text('Enlace copiado.'),
                            ),
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        minimumSize: const Size(0, 32),
                        side: BorderSide(color: theme.borderColor),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 14),
                      label: Text(isEs ? 'Copiar' : 'Copy', style: theme.labelSm),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _revocar(link),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.error,
                        side: BorderSide(color: theme.error.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        minimumSize: const Size(0, 32),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.block_rounded, size: 14),
                      label: Text(isEs ? 'Revocar ahora' : 'Revoke now',
                          style: theme.labelSm.copyWith(color: theme.error)),
                    ),
                  ],
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        if (expanded) {
                          _expandidos.remove(link.id);
                        } else {
                          _expandidos.add(link.id);
                        }
                      });
                      if (!expanded && !_auditorias.containsKey(link.id)) {
                        _cargarAuditoria(link.id);
                      }
                    },
                    icon: Icon(
                      expanded
                          ? Icons.expand_less_rounded
                          : Icons.history_rounded,
                      size: 16,
                    ),
                    label: Text(
                      expanded
                          ? (isEs ? 'Ocultar auditoría' : 'Hide audit')
                          : (isEs ? 'Ver auditoría' : 'View audit'),
                      style: theme.labelSm.copyWith(color: theme.primary),
                    ),
                  ),
                ],
              ),
              if (expanded) ...[
                Divider(height: 18, color: theme.borderColor),
                if (_cargandoAudit.contains(link.id))
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                else if (events.isEmpty)
                  Text(
                    isEs ? 'Sin eventos registrados aún.' : 'No events logged yet.',
                    style: theme.bodySm.copyWith(color: theme.secondaryText),
                  )
                else
                  Column(
                    children: events.map((ev) {
                      final ts = DateFormat('dd/MM HH:mm')
                          .format(ev.createdAt.toLocal());
                      final isWarn = ev.evento.contains('pin') ||
                          ev.evento.contains('bloqueado') ||
                          ev.evento.contains('revocado');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              isWarn
                                  ? Icons.warning_amber_rounded
                                  : Icons.check_circle_outline_rounded,
                              size: 15,
                              color: isWarn ? theme.error : theme.success,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${_labelEvento(ev.evento, isEs)} · $ts',
                                    style: theme.labelSm.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                  if (ev.detalle != null &&
                                      ev.detalle!.trim().isNotEmpty)
                                    Text(
                                      ev.detalle!.trim(),
                                      style: theme.bodySm.copyWith(
                                        fontSize: 11.5,
                                        color: theme.secondaryText,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
