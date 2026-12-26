import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';

/// Componente modular: Encabezado con datos del paciente, contacto y estado preferencial / colega.
class PatientHeaderCard extends StatelessWidget {
  final UsuariosRow? paciente;
  final bool esPrimeraConsulta;
  final VoidCallback onEditarFamiliarColega;
  final VoidCallback onEditarPaciente;
  final CitasRow? ultimaConsulta;
  final CitasRow? proximaConsulta;

  const PatientHeaderCard({
    super.key,
    required this.paciente,
    required this.esPrimeraConsulta,
    required this.onEditarFamiliarColega,
    required this.onEditarPaciente,
    this.ultimaConsulta,
    this.proximaConsulta,
  });

  String _calcularEdad(DateTime? fechaNac, bool isEs) {
    if (fechaNac == null) return '';
    final ahora = DateTime.now();
    int edad = ahora.year - fechaNac.year;
    if (ahora.month < fechaNac.month ||
        (ahora.month == fechaNac.month && ahora.day < fechaNac.day)) {
      edad--;
    }
    return isEs ? '$edad años' : '$edad yrs';
  }

  Future<void> _abrirLlamada(String? telefono) async {
    if (telefono == null || telefono.isEmpty) return;
    final uri = Uri.parse('tel:$telefono');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _abrirWhatsApp(String? telefono) async {
    if (telefono == null || telefono.isEmpty) return;
    final telLimpio = telefono.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse('https://wa.me/$telLimpio');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final p = paciente;
    final nombre = p?.nombre ?? (isEs ? 'Paciente' : 'Patient');
    final cedula = (p?.cedula ?? '').trim();
    final esMenorSinCi = p?.esMenorSinCedula == true;
    final email = (p?.email ?? '').trim();
    final telefono = (p?.telefono ?? '').trim();
    final ciudad = (p?.ciudadOrigen ?? '').trim();
    final esFamiliar = p?.esFamiliarMedico ?? false;
    final edadStr = _calcularEdad(p?.fechaNacimiento, isEs);
    final cedulaLabel = cedula.isNotEmpty
        ? '${isEs ? "C.I." : "ID"}: $cedula'
        : (esMenorSinCi
            ? (isEs ? 'Menor sin C.I.' : 'Minor without ID')
            : (isEs ? 'C.I.: Pendiente' : 'ID: Pending'));
    final ciudadLabel = ciudad.isNotEmpty
        ? ciudad
        : (isEs ? 'Ciudad: Pendiente' : 'City: Pending');
    final emailLabel = email.isNotEmpty
        ? email
        : (isEs ? 'Correo: Pendiente' : 'Email: Pending');
    final metaParts = <String>[
      cedulaLabel,
      if (edadStr.isNotEmpty) edadStr,
      ciudadLabel,
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        border: Border(bottom: BorderSide(color: theme.borderColor)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 60,
                      height: 60,
                      color: theme.primaryContainer,
                      child: p?.fotoUrl != null && p!.fotoUrl!.isNotEmpty
                          ? Image.network(
                              p.fotoUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.person_rounded,
                                size: 32,
                                color: theme.onPrimaryContainer,
                              ),
                            )
                          : Icon(
                              Icons.person_rounded,
                              size: 32,
                              color: theme.onPrimaryContainer,
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nombre,
                          style: theme.headlineMd,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          metaParts.join(' · '),
                          style: theme.bodySm.copyWith(
                            fontFeatures: const [
                              FontFeature.tabularFigures()
                            ],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          emailLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.bodySm.copyWith(
                            color: email.isNotEmpty ? theme.secondaryText : theme.warning,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Icons.edit_outlined,
                            size: 20, color: theme.primary),
                        onPressed: onEditarPaciente,
                        tooltip: isEs
                            ? 'Editar información del paciente'
                            : 'Edit patient information',
                      ),
                      if (telefono.isNotEmpty) ...[
                        IconButton(
                          icon: Icon(Icons.phone_outlined,
                              size: 20, color: theme.primary),
                          onPressed: () => _abrirLlamada(telefono),
                          tooltip: isEs ? 'Llamar al paciente' : 'Call patient',
                        ),
                        IconButton(
                          icon: Icon(Icons.chat_bubble_outline_rounded,
                              size: 20, color: theme.success),
                          onPressed: () => _abrirWhatsApp(telefono),
                          tooltip: 'WhatsApp',
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: esPrimeraConsulta
                          ? theme.warningContainer
                          : theme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          esPrimeraConsulta
                              ? Icons.fiber_new_rounded
                              : Icons.verified_outlined,
                          size: 14,
                          color: esPrimeraConsulta
                              ? theme.onWarningContainer
                              : theme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          esPrimeraConsulta
                              ? (isEs ? 'Primera consulta' : 'First visit')
                              : (isEs
                                  ? 'Paciente frecuente'
                                  : 'Returning patient'),
                          style: theme.labelSm.copyWith(
                            color: esPrimeraConsulta
                                ? theme.onWarningContainer
                                : theme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: onEditarFamiliarColega,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: esFamiliar
                            ? theme.successContainer
                            : theme.surfaceVariant,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: esFamiliar
                              ? theme.success.withValues(alpha: 0.35)
                              : theme.borderColor,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            esFamiliar
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 13,
                            color: esFamiliar
                                ? theme.onSuccessContainer
                                : theme.secondaryText,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            esFamiliar
                                ? '${isEs ? "Familiar de colega" : "Colleague family"} (${p?.lazoFamiliar ?? (isEs ? "Colega" : "Colleague")})'
                                : (isEs
                                    ? 'Definir cortesía / colega'
                                    : 'Set colleague courtesy'),
                            style: theme.labelSm.copyWith(
                              color: esFamiliar
                                  ? theme.onSuccessContainer
                                  : theme.secondaryText,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.edit_outlined,
                            size: 12,
                            color: esFamiliar
                                ? theme.onSuccessContainer
                                : theme.secondaryText,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildConsultasTrackingCard(context, theme, isEs),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConsultasTrackingCard(
      BuildContext context, FlutterFlowTheme theme, bool isEs) {
    final ultDt = ultimaConsulta?.fechaHora?.toLocal();
    final proxDt = proximaConsulta?.fechaHora?.toLocal();

    final ultStr = ultDt != null
        ? DateFormat('dd/MM/yyyy · hh:mm a').format(ultDt)
        : (isEs ? 'Sin consultas previas' : 'No prior visits');

    final proxStr = proxDt != null
        ? DateFormat('dd/MM/yyyy · hh:mm a').format(proxDt)
        : (isEs ? 'Ninguna programada' : 'None scheduled');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.surfaceVariant,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(Icons.history_rounded,
                    size: 16, color: theme.secondaryText),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEs ? 'Última consulta' : 'Last visit',
                        style: theme.labelSm.copyWith(fontSize: 10.5),
                      ),
                      Text(
                        ultStr,
                        style: theme.labelMd.copyWith(
                          color: ultDt != null
                              ? theme.primaryText
                              : theme.secondaryText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 28,
            width: 1,
            color: theme.borderColor,
            margin: const EdgeInsets.symmetric(horizontal: 10),
          ),
          Expanded(
            child: Row(
              children: [
                Icon(
                  Icons.event_available_rounded,
                  size: 16,
                  color: proxDt != null ? theme.success : theme.secondaryText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEs ? 'Próxima consulta' : 'Next visit',
                        style: theme.labelSm.copyWith(
                          fontSize: 10.5,
                          color: proxDt != null
                              ? theme.success
                              : theme.secondaryText,
                        ),
                      ),
                      Text(
                        proxStr,
                        style: theme.labelMd.copyWith(
                          color: proxDt != null
                              ? theme.primaryText
                              : theme.secondaryText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
