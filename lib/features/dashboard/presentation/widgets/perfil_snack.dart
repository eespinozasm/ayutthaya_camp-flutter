import 'package:flutter/material.dart';

import '../../../../core/ui/dash_style.dart';

enum PerfilSnackKind { ok, error, info }

/// Snackbar flotante oscuro con borde del color del estado (verde = listo,
/// rojo = error, naranja = aviso). Reemplaza al que se encolaba en rojo/verde
/// plano; si hay uno visible lo reemplaza.
void mostrarPerfilSnack(
  BuildContext context,
  String mensaje, {
  PerfilSnackKind kind = PerfilSnackKind.ok,
  Duration duration = const Duration(seconds: 4),
}) {
  final (Color color, IconData icono) = switch (kind) {
    PerfilSnackKind.ok => (DashColors.green, Icons.check_circle_rounded),
    PerfilSnackKind.error => (DashColors.red, Icons.error_outline_rounded),
    PerfilSnackKind.info => (
      DashColors.orangeSoft,
      Icons.mark_email_read_outlined,
    ),
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: DashColors.surface,
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        duration: duration,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: color.withValues(alpha: 0.65), width: 1.2),
        ),
        content: Row(
          children: [
            Icon(icono, color: color, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                mensaje,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}
