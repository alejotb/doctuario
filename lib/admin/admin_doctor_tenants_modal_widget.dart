import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/admin_tenant_service.dart';
import '/services/i18n_service.dart';
import 'components/admin_doctor_config_sheet_widget.dart';

/// Modal emergente para la gestión y aprobación de consultorios médicos (tenants).
///
/// Muestra los doctores registrados que necesitan aprobación y permite abrir
/// la configuración de su cuenta y base de datos privada en un modal interactivo.
class AdminDoctorTenantsModalWidget extends StatefulWidget {
  const AdminDoctorTenantsModalWidget({super.key, this.onUpdated});

  final VoidCallback? onUpdated;

  /// Verifica contra el servidor que el usuario autenticado sea administrador.
  static Future<bool> _esAdminAutorizado() async {
    final user = SupaFlow.client.auth.currentUser;
    if (user == null) return false;
    final rol = await DualDatabaseConfig.instance.resolveUserRole(user);
    return rol == 'administrador';
  }

  /// Despliega el modal adaptado para móvil (Bottom Sheet) o escritorio (Dialog).
  static Future<void> show(BuildContext context, {VoidCallback? onUpdated}) async {
    if (!await _esAdminAutorizado() || !context.mounted) return;
    final isDesktop = MediaQuery.sizeOf(context).width >= 768;

    if (isDesktop) {
      await showDialog(
        context: context,
        barrierColor: Colors.black.withValues(alpha: 0.3),
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: SizedBox(
            width: 640.0,
            height: 680.0,
            child: AdminDoctorTenantsModalWidget(onUpdated: onUpdated),
          ),
        ),
      );
    } else {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => FractionallySizedBox(
          heightFactor: 0.88,
          child: AdminDoctorTenantsModalWidget(onUpdated: onUpdated),
        ),
      );
    }
  }

  /// Abre directamente el modal de configuración y activación de base de datos para un doctor específico.
  static Future<void> showConfigForDoctor(
    BuildContext context,
    DoctorPendingRequest doc, {
    VoidCallback? onUpdated,
  }) async {
    if (!await _esAdminAutorizado() || !context.mounted) return;
    await AdminDoctorConfigSheetWidget.show(
      context,
      doc,
      onUpdated: onUpdated,
    );
  }

  @override
  State<AdminDoctorTenantsModalWidget> createState() => _AdminDoctorTenantsModalWidgetState();
}

class _AdminDoctorTenantsModalWidgetState extends State<AdminDoctorTenantsModalWidget> {
  bool _isLoading = true;
  bool _soloPendientes = true;
  List<DoctorPendingRequest> _solicitudes = [];

  @override
  void initState() {
    super.initState();
    _verificarYCargar();
  }

  Future<void> _verificarYCargar() async {
    final autorizado = await AdminDoctorTenantsModalWidget._esAdminAutorizado();
    if (!mounted) return;
    if (!autorizado) {
      Navigator.of(context).pop();
      return;
    }
    await _cargarSolicitudes();
  }

  Future<void> _cargarSolicitudes() async {
    setState(() => _isLoading = true);
    final items = await AdminTenantService.instance.listarSolicitudesDoctores(
      soloPendientes: _soloPendientes,
    );
    if (mounted) {
      setState(() {
        _solicitudes = items;
        _isLoading = false;
      });
    }
  }

  void _abrirConfiguracionCuenta(DoctorPendingRequest doc) {
    AdminDoctorTenantsModalWidget.showConfigForDoctor(
      context,
      doc,
      onUpdated: () {
        _cargarSolicitudes();
        widget.onUpdated?.call();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final pendientesCount = _solicitudes.where((s) => !s.isAprobado).length;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(color: theme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: theme.isDark ? 0.35 : 0.14),
            blurRadius: 20.0,
            offset: const Offset(0.0, 8.0),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18.0),
        child: Column(
          children: [
            // Cabecera superior
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 14.0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7)
                          .withValues(alpha: theme.isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Icon(
                      Icons.domain_verification_rounded,
                      color: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
                      size: 20.0,
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEs ? 'Aprobación de Consultorios' : 'Medical Tenants Approval',
                          style: GoogleFonts.plusJakartaSans(fontSize: 17.0, fontWeight: FontWeight.bold, color: theme.primaryText),
                        ),
                        Text(
                          isEs ? 'Doctores registrados que necesitan aprobación' : 'Registered doctors awaiting approval',
                          style: GoogleFonts.plusJakartaSans(fontSize: 12.0, color: theme.secondaryText),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.refresh_rounded, size: 20.0, color: theme.secondaryText),
                    onPressed: _cargarSolicitudes,
                    tooltip: isEs ? 'Actualizar' : 'Refresh',
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, size: 20.0, color: theme.secondaryText),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(height: 1.0, color: theme.borderColor),

            // Filtros de estado
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text(
                      isEs ? 'Pendientes ($pendientesCount)' : 'Pending ($pendientesCount)',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.0,
                        fontWeight: FontWeight.bold,
                        color: _soloPendientes
                            ? (theme.isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E))
                            : theme.primaryText,
                      ),
                    ),
                    selected: _soloPendientes,
                    backgroundColor: theme.surfaceTint,
                    selectedColor: const Color(0xFFF59E0B)
                        .withValues(alpha: theme.isDark ? 0.25 : 0.22),
                    onSelected: (_) {
                      setState(() => _soloPendientes = true);
                      _cargarSolicitudes();
                    },
                  ),
                  const SizedBox(width: 8.0),
                  ChoiceChip(
                    label: Text(
                      isEs ? 'Todos los Doctores' : 'All Doctors',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w500,
                        color: !_soloPendientes
                            ? (theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1))
                            : theme.primaryText,
                      ),
                    ),
                    selected: !_soloPendientes,
                    backgroundColor: theme.surfaceTint,
                    selectedColor: const Color(0xFF0284C7)
                        .withValues(alpha: theme.isDark ? 0.25 : 0.16),
                    onSelected: (_) {
                      setState(() => _soloPendientes = false);
                      _cargarSolicitudes();
                    },
                  ),
                ],
              ),
            ),

            // Lista de doctores
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF0284C7)))
                  : _solicitudes.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.check_circle_outline_rounded, size: 48.0, color: Color(0xFF10B981)),
                                const SizedBox(height: 12.0),
                                Text(
                                  isEs ? 'No hay solicitudes pendientes' : 'No pending requests',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 16.0, fontWeight: FontWeight.bold, color: theme.primaryText),
                                ),
                                const SizedBox(height: 4.0),
                                Text(
                                  isEs ? 'Todos los médicos registrados cuentan con su consultorio activo.' : 'All registered doctors are approved.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: theme.secondaryText),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                          itemCount: _solicitudes.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10.0),
                          itemBuilder: (ctx, i) {
                            final doc = _solicitudes[i];
                            final isAprobado = doc.isAprobado;

                            return Material(
                              color: isAprobado
                                  ? theme.surfaceTint
                                  : const Color(0xFFF59E0B)
                                      .withValues(alpha: theme.isDark ? 0.14 : 0.08),
                              borderRadius: BorderRadius.circular(12.0),
                              child: InkWell(
                                onTap: () => _abrirConfiguracionCuenta(doc),
                                borderRadius: BorderRadius.circular(12.0),
                                child: Container(
                                  padding: const EdgeInsets.all(14.0),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12.0),
                                    border: Border.all(
                                      color: isAprobado
                                          ? theme.borderColor
                                          : const Color(0xFFF59E0B)
                                              .withValues(alpha: theme.isDark ? 0.45 : 0.40),
                                      width: 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: isAprobado
                                            ? const Color(0xFF16A34A)
                                                .withValues(alpha: theme.isDark ? 0.22 : 0.14)
                                            : const Color(0xFFD97706)
                                                .withValues(alpha: theme.isDark ? 0.22 : 0.14),
                                        child: Icon(
                                          Icons.medical_services_rounded,
                                          color: isAprobado
                                              ? (theme.isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A))
                                              : (theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)),
                                          size: 19.0,
                                        ),
                                      ),
                                      const SizedBox(width: 12.0),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              doc.nombre,
                                              style: GoogleFonts.plusJakartaSans(fontSize: 14.0, fontWeight: FontWeight.bold, color: theme.primaryText),
                                            ),
                                            const SizedBox(height: 2.0),
                                            Text(
                                              '${doc.email} • ${doc.especialidad}',
                                              style: GoogleFonts.plusJakartaSans(fontSize: 12.0, color: theme.secondaryText),
                                            ),
                                            const SizedBox(height: 4.0),
                                            Wrap(
                                              spacing: 6.0,
                                              runSpacing: 4.0,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.0),
                                                  decoration: BoxDecoration(
                                                    color: isAprobado
                                                        ? const Color(0xFF16A34A)
                                                            .withValues(alpha: theme.isDark ? 0.22 : 0.14)
                                                        : const Color(0xFFD97706)
                                                            .withValues(alpha: theme.isDark ? 0.22 : 0.14),
                                                    borderRadius: BorderRadius.circular(6.0),
                                                  ),
                                                  child: Text(
                                                    isAprobado ? (isEs ? 'Activo' : 'Active') : (isEs ? 'Pendiente' : 'Pending'),
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.bold,
                                                      color: isAprobado
                                                          ? (theme.isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A))
                                                          : (theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)),
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.0),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFF0284C7)
                                                        .withValues(alpha: theme.isDark ? 0.20 : 0.10),
                                                    borderRadius: BorderRadius.circular(6.0),
                                                    border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.35)),
                                                  ),
                                                  child: Text(
                                                    '${doc.plan.toUpperCase()} • \$${doc.precioMensual.toStringAsFixed(0)}/m',
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.bold,
                                                      color: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
                                                    ),
                                                  ),
                                                ),
                                                if (doc.modoSoloLectura)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.0),
                                                    decoration: BoxDecoration(
                                                      color: Colors.red.withValues(alpha: theme.isDark ? 0.22 : 0.12),
                                                      borderRadius: BorderRadius.circular(6.0),
                                                    ),
                                                    child: Text(
                                                      isEs ? 'Solo Lectura' : 'Read Only',
                                                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.redAccent),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8.0),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          ElevatedButton(
                                            onPressed: () => _abrirConfiguracionCuenta(doc),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: isAprobado ? theme.cardSurface : const Color(0xFF0284C7),
                                              foregroundColor: isAprobado ? theme.primaryText : Colors.white,
                                              side: isAprobado ? BorderSide(color: theme.borderColor) : null,
                                              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                                              elevation: 0.0,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                                            ),
                                            child: Text(
                                              isAprobado ? (isEs ? 'Configurar' : 'Config') : (isEs ? 'Activar' : 'Activate'),
                                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                          if (!isAprobado) ...[
                                            const SizedBox(height: 6.0),
                                            OutlinedButton(
                                              onPressed: () async {
                                                final ok = await AdminTenantService.instance.solicitarCredencialesDoctor(doc.idDoctor);
                                                if (ok && context.mounted) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(
                                                      backgroundColor: const Color(0xFF0284C7),
                                                      content: Text(
                                                        isEs
                                                            ? 'Solicitud de registro médico enviada a Dr(a). ${doc.nombre}.'
                                                            : 'License number request sent to Dr. ${doc.nombre}.',
                                                      ),
                                                    ),
                                                  );
                                                  _cargarSolicitudes();
                                                }
                                              },
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: theme.isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
                                                side: BorderSide(
                                                  color: const Color(0xFFF59E0B)
                                                      .withValues(alpha: theme.isDark ? 0.55 : 0.65),
                                                ),
                                                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                                                minimumSize: const Size(0, 28),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                                              ),
                                              child: Text(
                                                isEs ? 'Pedir Registro' : 'Request ID',
                                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
