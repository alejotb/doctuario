import 'package:flutter/foundation.dart';
import '../backend/supabase/supabase.dart';
import 'notifications_service.dart';

/// Configuración opcional de datos de pago del consultorio médico
/// (sin pasarela de pagos; solo informativo para que el paciente adjunte captura).
class DoctorPaymentMethods {
  final String pagoMovilBanco;
  final String pagoMovilTelefono;
  final String pagoMovilCedula;
  final String transferenciaBanco;
  final String transferenciaCuenta;
  final String transferenciaTitular;
  final String transferenciaRif;
  final String zelleCorreo;
  final String zelleTitular;
  final bool aceptaEfectivo;
  final String notasAdicionales;

  const DoctorPaymentMethods({
    this.pagoMovilBanco = '',
    this.pagoMovilTelefono = '',
    this.pagoMovilCedula = '',
    this.transferenciaBanco = '',
    this.transferenciaCuenta = '',
    this.transferenciaTitular = '',
    this.transferenciaRif = '',
    this.zelleCorreo = '',
    this.zelleTitular = '',
    this.aceptaEfectivo = true,
    this.notasAdicionales = '',
  });

  bool get tienePagoMovil =>
      pagoMovilTelefono.trim().isNotEmpty && pagoMovilCedula.trim().isNotEmpty;

  bool get tieneTransferencia => transferenciaCuenta.trim().isNotEmpty;

  bool get tieneZelle => zelleCorreo.trim().isNotEmpty;

  bool get tieneMetodosDigitales =>
      tienePagoMovil || tieneTransferencia || tieneZelle;

  bool get tieneAlgunMetodo =>
      tieneMetodosDigitales || aceptaEfectivo || notasAdicionales.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'pago_movil_banco': pagoMovilBanco.trim(),
        'pago_movil_telefono': pagoMovilTelefono.trim(),
        'pago_movil_cedula': pagoMovilCedula.trim(),
        'transferencia_banco': transferenciaBanco.trim(),
        'transferencia_cuenta': transferenciaCuenta.trim(),
        'transferencia_titular': transferenciaTitular.trim(),
        'transferencia_rif': transferenciaRif.trim(),
        'zelle_correo': zelleCorreo.trim(),
        'zelle_titular': zelleTitular.trim(),
        'acepta_efectivo': aceptaEfectivo,
        'notas_adicionales': notasAdicionales.trim(),
      };

  factory DoctorPaymentMethods.fromJson(Map<String, dynamic> map) {
    return DoctorPaymentMethods(
      pagoMovilBanco: map['pago_movil_banco']?.toString() ?? '',
      pagoMovilTelefono: map['pago_movil_telefono']?.toString() ?? '',
      pagoMovilCedula: map['pago_movil_cedula']?.toString() ?? '',
      transferenciaBanco: map['transferencia_banco']?.toString() ?? '',
      transferenciaCuenta: map['transferencia_cuenta']?.toString() ?? '',
      transferenciaTitular: map['transferencia_titular']?.toString() ?? '',
      transferenciaRif: map['transferencia_rif']?.toString() ?? '',
      zelleCorreo: map['zelle_correo']?.toString() ?? '',
      zelleTitular: map['zelle_titular']?.toString() ?? '',
      aceptaEfectivo: map['acepta_efectivo'] != false,
      notasAdicionales: map['notas_adicionales']?.toString() ?? '',
    );
  }
}

/// Servicio para gestionar datos de pago del consultorio y comprobantes/capturas
/// subidos por el paciente para verificación manual por la secretaria o el médico.
class PaymentProofService {
  PaymentProofService._();
  static final PaymentProofService instance = PaymentProofService._();

  static const String bucketName = 'comprobantes_pago';
  static const int maxFileBytes = 5 * 1024 * 1024; // 5 MB

  Future<DoctorPaymentMethods?> obtenerDatosPagoDoctor(String idDoctor) async {
    if (idDoctor.isEmpty) return null;
    try {
      final row = await SupaFlow.client
          .from('doctores')
          .select('datos_pago')
          .eq('id', idDoctor)
          .maybeSingle();
      final raw = row?['datos_pago'];
      if (raw is Map) {
        final methods =
            DoctorPaymentMethods.fromJson(Map<String, dynamic>.from(raw));
        return methods.tieneAlgunMetodo ? methods : null;
      }
    } catch (e) {
      debugPrint('PaymentProofService: Error leyendo datos_pago: $e');
    }
    return null;
  }

  Future<bool> guardarDatosPagoDoctor({
    required String idDoctor,
    required DoctorPaymentMethods methods,
  }) async {
    try {
      await SupaFlow.client
          .from('doctores')
          .update({'datos_pago': methods.toJson()})
          .eq('id', idDoctor);
      return true;
    } catch (e) {
      debugPrint('PaymentProofService: Error guardando datos_pago: $e');
      return false;
    }
  }

  /// Sube una captura o PDF de comprobante de pago al bucket privado `comprobantes_pago`
  /// y retorna la ruta relativa segura para almacenar en `citas.comprobante_pago_url`.
  Future<String> subirComprobantePago({
    required String idPaciente,
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (bytes.lengthInBytes > maxFileBytes) {
      throw Exception('El comprobante supera el tamaño máximo permitido de 5 MB.');
    }
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')
        : 'jpg';
    final safeExt = ext.isEmpty ? 'jpg' : ext;
    final storagePath =
        'pacientes/$idPaciente/comprobante_${DateTime.now().millisecondsSinceEpoch}.$safeExt';

    String contentType = 'image/jpeg';
    if (safeExt == 'png') contentType = 'image/png';
    if (safeExt == 'webp') contentType = 'image/webp';
    if (safeExt == 'pdf') contentType = 'application/pdf';

    await SupaFlow.client.storage.from(bucketName).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            upsert: false,
          ),
        );
    return storagePath;
  }

  /// Genera una URL firmada temporal para que la secretaria o el médico revisen el comprobante.
  Future<String?> obtenerUrlFirmadaComprobante(
    String? storagePath, {
    int expiresIn = 3600,
  }) async {
    if (storagePath == null || storagePath.trim().isEmpty) return null;
    final clean = storagePath.trim();
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }
    try {
      return await SupaFlow.client.storage
          .from(bucketName)
          .createSignedUrl(clean, expiresIn);
    } catch (e) {
      debugPrint('PaymentProofService: Error generando URL firmada: $e');
      return null;
    }
  }

  /// Permite a la secretaria o al doctor aprobar o rechazar un comprobante de pago.
  Future<bool> verificarComprobanteCita({
    required String idCita,
    required String? idPaciente,
    required bool aprobar,
    String? motivoRechazo,
  }) async {
    final operadorId = SupaFlow.client.auth.currentUser?.id;
    final nuevoEstado = aprobar ? 'verificado' : 'rechazado';
    try {
      await SupaFlow.client.from('citas').update({
        'estado_pago_cita': nuevoEstado,
        if (operadorId != null) 'pago_verificado_por': operadorId,
        'pago_verificado_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', idCita);

      // Notificar al paciente o a su representante
      if (idPaciente != null && idPaciente.isNotEmpty) {
        String targetUid = idPaciente;
        try {
          final pac = await SupaFlow.client
              .from('pacientes')
              .select('id_usuario, id_usuario_representante')
              .eq('id', idPaciente)
              .maybeSingle();
          final rep = pac?['id_usuario_representante']?.toString();
          final usr = pac?['id_usuario']?.toString();
          if (usr != null && usr.isNotEmpty) {
            targetUid = usr;
          } else if (rep != null && rep.isNotEmpty) {
            targetUid = rep;
          }
        } catch (_) {}

        await NotificationsService.instance.crearNotificacion(
          idUsuario: targetUid,
          idCita: idCita,
          tipo: aprobar ? 'pago_verificado' : 'pago_rechazado',
          titulo: aprobar
              ? '✅ Comprobante de Pago Verificado'
              : '⚠️ Comprobante de Pago Observado',
          mensaje: aprobar
              ? 'El consultorio ha verificado exitosamente tu comprobante de pago.'
              : (motivoRechazo != null && motivoRechazo.trim().isNotEmpty
                  ? 'No se pudo validar tu comprobante: ${motivoRechazo.trim()}. Por favor comunícate con recepción.'
                  : 'No se pudo validar tu comprobante de pago. Por favor verifica la referencia o comunícate con recepción.'),
        );
      }
      return true;
    } catch (e) {
      debugPrint('PaymentProofService: Error verificando comprobante: $e');
      return false;
    }
  }
}
