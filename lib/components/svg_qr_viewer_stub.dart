import 'package:flutter/material.dart';

/// Respaldo para plataformas no-Web: guía al usuario a ingresar la clave secreta manual.
Widget buildSvgQrCode({
  required String svgDataUri,
  double size = 200,
}) {
  return Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE2E8F0)),
    ),
    child: const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.qr_code_2_rounded, size: 72, color: Color(0xFF0F172A)),
        SizedBox(height: 8),
        Text(
          'Usa la clave manual de abajo en tu app autenticadora',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
        ),
      ],
    ),
  );
}
