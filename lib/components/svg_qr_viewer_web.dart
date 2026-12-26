// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

final Set<String> _registeredQrViews = <String>{};

/// Renderiza el código QR SVG provisto por Supabase Auth MFA como imagen vectorial nítida en Web.
Widget buildSvgQrCode({
  required String svgDataUri,
  double size = 200,
}) {
  // Supabase gotrue antepone 'data:image/svg+xml;utf-8,<svg...>' sin URL-encode;
  // codificamos el cuerpo SVG para que todos los navegadores lo rendericen con nitidez.
  String safeSrc = svgDataUri.trim();
  const prefix = 'data:image/svg+xml;utf-8,';
  if (safeSrc.startsWith(prefix)) {
    final rawSvg = safeSrc.substring(prefix.length);
    safeSrc = 'data:image/svg+xml;charset=utf-8,${Uri.encodeComponent(rawSvg)}';
  }

  final viewType = 'doctuario-mfa-qr-${safeSrc.hashCode}';
  if (!_registeredQrViews.contains(viewType)) {
    _registeredQrViews.add(viewType);
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final img = html.ImageElement()
        ..src = safeSrc
        ..alt = 'Código QR de verificación en dos pasos (2FA)'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.objectFit = 'contain'
        ..style.display = 'block';
      return img;
    });
  }

  return Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE2E8F0)),
    ),
    child: HtmlElementView(viewType: viewType),
  );
}
