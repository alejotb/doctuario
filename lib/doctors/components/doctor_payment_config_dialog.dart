import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/i18n_service.dart';
import '/services/payment_proof_service.dart';

/// Diálogo opcional para que el médico configure sus datos de pago
/// (Pago Móvil, Transferencia Bancaria, Zelle, Efectivo) visibles al paciente al agendar.
class DoctorPaymentConfigDialog extends StatefulWidget {
  final String idDoctor;

  const DoctorPaymentConfigDialog({super.key, required this.idDoctor});

  static Future<bool?> show(BuildContext context, {required String idDoctor}) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => DoctorPaymentConfigDialog(idDoctor: idDoctor),
    );
  }

  @override
  State<DoctorPaymentConfigDialog> createState() =>
      _DoctorPaymentConfigDialogState();
}

class _DoctorPaymentConfigDialogState extends State<DoctorPaymentConfigDialog> {
  final _pmBancoCtrl = TextEditingController();
  final _pmTlfCtrl = TextEditingController();
  final _pmCedulaCtrl = TextEditingController();
  final _trBancoCtrl = TextEditingController();
  final _trCuentaCtrl = TextEditingController();
  final _trTitularCtrl = TextEditingController();
  final _trRifCtrl = TextEditingController();
  final _zelleCorreoCtrl = TextEditingController();
  final _zelleTitularCtrl = TextEditingController();
  final _notasCtrl = TextEditingController();
  bool _aceptaEfectivo = true;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    for (final c in [
      _pmBancoCtrl,
      _pmTlfCtrl,
      _pmCedulaCtrl,
      _trBancoCtrl,
      _trCuentaCtrl,
      _trTitularCtrl,
      _trRifCtrl,
      _zelleCorreoCtrl,
      _zelleTitularCtrl,
      _notasCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    final data = await PaymentProofService.instance
        .obtenerDatosPagoDoctor(widget.idDoctor);
    if (data != null) {
      _pmBancoCtrl.text = data.pagoMovilBanco;
      _pmTlfCtrl.text = data.pagoMovilTelefono;
      _pmCedulaCtrl.text = data.pagoMovilCedula;
      _trBancoCtrl.text = data.transferenciaBanco;
      _trCuentaCtrl.text = data.transferenciaCuenta;
      _trTitularCtrl.text = data.transferenciaTitular;
      _trRifCtrl.text = data.transferenciaRif;
      _zelleCorreoCtrl.text = data.zelleCorreo;
      _zelleTitularCtrl.text = data.zelleTitular;
      _aceptaEfectivo = data.aceptaEfectivo;
      _notasCtrl.text = data.notasAdicionales;
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _guardar() async {
    final isEs = I18nService.instance.isSpanish;
    setState(() => _isSaving = true);
    final methods = DoctorPaymentMethods(
      pagoMovilBanco: _pmBancoCtrl.text,
      pagoMovilTelefono: _pmTlfCtrl.text,
      pagoMovilCedula: _pmCedulaCtrl.text,
      transferenciaBanco: _trBancoCtrl.text,
      transferenciaCuenta: _trCuentaCtrl.text,
      transferenciaTitular: _trTitularCtrl.text,
      transferenciaRif: _trRifCtrl.text,
      zelleCorreo: _zelleCorreoCtrl.text,
      zelleTitular: _zelleTitularCtrl.text,
      aceptaEfectivo: _aceptaEfectivo,
      notasAdicionales: _notasCtrl.text,
    );
    final ok = await PaymentProofService.instance.guardarDatosPagoDoctor(
      idDoctor: widget.idDoctor,
      methods: methods,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEs
                ? '✅ Datos de pago guardados. Los pacientes podrán adjuntar su comprobante al solicitar cita.'
                : '✅ Payment details saved. Patients can now attach their receipt when booking.',
          ),
          backgroundColor: const Color(0xFF0F766E),
        ),
      );
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEs ? 'No se pudieron guardar los datos de pago.' : 'Could not save payment details.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Widget _field(
    FlutterFlowTheme theme,
    TextEditingController ctrl,
    String label,
    String hint, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: ctrl,
        maxLines: maxLines,
        style: TextStyle(fontSize: 13, color: theme.primaryText),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final accentPurple = theme.isDark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      backgroundColor: theme.cardSurface,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF0D9488).withValues(alpha: theme.isDark ? 0.22 : 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.account_balance_wallet_rounded,
                color: theme.isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488), size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isEs ? 'Datos de Pago del Consultorio' : 'Clinic Payment Details',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.primaryText),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: _isLoading
            ? const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isEs
                          ? 'Configura opcionalmente tus cuentas para que tus pacientes puedan pagar por fuera y subir su captura/referencia para que recepción lo verifique.'
                          : 'Optionally configure your payment accounts so patients can upload a receipt screenshot for reception to verify.',
                      style: TextStyle(fontSize: 12, color: theme.secondaryText),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isEs ? '📱 Pago Móvil' : '📱 Mobile Payment (Pago Móvil)',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: accentBlue),
                    ),
                    const SizedBox(height: 6),
                    _field(theme, _pmBancoCtrl, isEs ? 'Banco' : 'Bank', isEs ? 'Ej: Banesco / Mercantil / BDV' : 'E.g.: Banesco / Mercantil / BDV'),
                    _field(theme, _pmTlfCtrl, isEs ? 'Teléfono' : 'Phone', isEs ? 'Ej: 0414-1234567' : 'E.g.: 0414-1234567'),
                    _field(theme, _pmCedulaCtrl, isEs ? 'Cédula o RIF' : 'ID / Tax ID', isEs ? 'Ej: V-12345678' : 'E.g.: V-12345678'),
                    const SizedBox(height: 10),
                    Text(
                      isEs ? '🏦 Transferencia Bancaria' : '🏦 Bank Wire / Transfer',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: accentBlue),
                    ),
                    const SizedBox(height: 6),
                    _field(theme, _trBancoCtrl, isEs ? 'Banco' : 'Bank', isEs ? 'Ej: Banco Mercantil' : 'E.g.: Mercantil Bank'),
                    _field(theme, _trCuentaCtrl, isEs ? 'Número de Cuenta' : 'Account Number', isEs ? '20 dígitos' : '20 digits'),
                    _field(theme, _trTitularCtrl, isEs ? 'Titular' : 'Account Holder', isEs ? 'Nombre del titular' : 'Holder full name'),
                    _field(theme, _trRifCtrl, isEs ? 'Cédula / RIF' : 'ID / Tax ID', isEs ? 'Ej: J-12345678-9' : 'E.g.: J-12345678-9'),
                    const SizedBox(height: 10),
                    Text(
                      isEs ? '💵 Zelle (Opcional)' : '💵 Zelle (Optional)',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: accentPurple),
                    ),
                    const SizedBox(height: 6),
                    _field(theme, _zelleCorreoCtrl, isEs ? 'Correo o Teléfono Zelle' : 'Zelle Email or Phone',
                        isEs ? 'Ej: consultorio@gmail.com' : 'E.g.: clinic@gmail.com'),
                    _field(theme, _zelleTitularCtrl, isEs ? 'Titular Zelle' : 'Zelle Holder', isEs ? 'Nombre registrado' : 'Registered name'),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        isEs
                            ? 'Acepta pago en efectivo / punto en consultorio'
                            : 'Accepts cash / in-office payment',
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: theme.primaryText),
                      ),
                      value: _aceptaEfectivo,
                      onChanged: (v) => setState(() => _aceptaEfectivo = v),
                    ),
                    _field(
                      theme,
                      _notasCtrl,
                      isEs ? 'Indicaciones adicionales (opcional)' : 'Additional instructions (optional)',
                      isEs
                          ? 'Ej: Tasa BCV del día. Enviar captura con número de referencia.'
                          : 'E.g.: Daily exchange rate. Attach screenshot with reference number.',
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
          child: Text(isEs ? 'Cancelar' : 'Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _isSaving ? null : _guardar,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0D9488),
            foregroundColor: Colors.white,
          ),
          icon: _isSaving
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.save_rounded, size: 16),
          label: Text(isEs ? 'Guardar Datos' : 'Save Details'),
        ),
      ],
    );
  }
}
