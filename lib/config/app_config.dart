/// Configuración centralizada de constantes de soporte y plataforma Doctuario.
class AppConfig {
  AppConfig._();

  /// Número oficial de soporte técnico y comercial vía WhatsApp (sin '+', formato E.164).
  static const String supportWhatsAppNumber = '584167723234';

  /// Formato legible para mostrar en la interfaz de usuario.
  static const String supportWhatsAppDisplay = '+58 416-7723234';

  /// Correo electrónico oficial de soporte.
  static const String supportEmail = 'soporte@doctuario.com';

  /// Genera el enlace directo `https://wa.me/584167723234?text=...` con el mensaje codificado.
  static Uri buildSupportWhatsAppUri(String message) {
    return Uri.parse(
      'https://wa.me/$supportWhatsAppNumber?text=${Uri.encodeComponent(message)}',
    );
  }
}
