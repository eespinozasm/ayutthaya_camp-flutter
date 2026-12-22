import 'package:flutter/material.dart';

import '../../../../core/ui/dash_style.dart';

/// Contenido estándar de las hojas inferiores de estado (resultado del
/// check-in, cancelar reserva, QR inválido): icono en un círculo teñido,
/// título en mayúsculas, mensaje, un bloque opcional y los botones.
///
/// Se muestra dentro de `showDashSheet`, que aporta el fondo, el asa y los
/// márgenes.
class MisClasesSheetBody extends StatelessWidget {
  final IconData icon;

  /// Color del icono, del círculo y de su resplandor.
  final Color tone;
  final String title;
  final String? message;

  /// Bloque centrado bajo el mensaje (p. ej. la hora y el tipo de clase).
  final Widget? extra;
  final List<Widget> actions;

  const MisClasesSheetBody({
    super.key,
    required this.icon,
    required this.tone,
    required this.title,
    this.message,
    this.extra,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            key: const ValueKey('sheet_icon'),
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tone.withValues(alpha: 0.16),
              border: Border.all(color: tone.withValues(alpha: 0.5), width: 2),
              boxShadow: [
                BoxShadow(color: tone.withValues(alpha: 0.28), blurRadius: 40),
              ],
            ),
            child: Icon(icon, size: 44, color: tone),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          title.toUpperCase(),
          textAlign: TextAlign.center,
          style: dashDisplay(size: 32, letterSpacing: 1, height: 1.05),
        ),
        if (message != null && message!.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.68),
            ),
          ),
        ],
        if (extra != null) ...[
          const SizedBox(height: 14),
          Center(child: extra),
        ],
        if (actions.isNotEmpty) const SizedBox(height: 22),
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          actions[i],
        ],
      ],
    );
  }
}
