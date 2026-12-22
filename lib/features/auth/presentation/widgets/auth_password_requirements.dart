import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'auth_logic.dart';

/// Verde del texto de un requisito cumplido.
const Color authRequirementMetColor = Color(0xFF34D399);

/// Etiqueta de un requisito: gris mientras no se cumple, verde con check
/// cuando sí.
class AuthRequirementChip extends StatelessWidget {
  final String label;
  final bool met;

  const AuthRequirementChip({
    super.key,
    required this.label,
    required this.met,
  });

  @override
  Widget build(BuildContext context) {
    final color = met ? authRequirementMetColor : DashColors.muted;
    return Semantics(
      label: '$label, ${met ? 'cumplido' : 'pendiente'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: met
                  ? DashColors.green.withValues(alpha: 0.2)
                  : Colors.white.withValues(alpha: 0.08),
            ),
            child: met
                ? const Icon(
                    Icons.check_rounded,
                    size: 11,
                    color: authRequirementMetColor,
                  )
                : null,
          ),
          const SizedBox(width: 6),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 160),
            // Parte del estilo ambiente (misma fuente que el resto del texto).
            style: DefaultTextStyle.of(
              context,
            ).style.copyWith(fontSize: 12.5, color: color, height: 1.2),
            child: Text(label),
          ),
        ],
      ),
    );
  }
}

/// Requisitos de contraseña en vivo: escucha el controlador y marca en verde
/// cada regla que se cumple (mismas reglas que la validación del campo).
class AuthPasswordRequirements extends StatelessWidget {
  final TextEditingController controller;

  const AuthPasswordRequirements({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final r in passwordRequirements(value.text))
              AuthRequirementChip(label: r.label, met: r.met),
          ],
        );
      },
    );
  }
}
