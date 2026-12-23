import 'package:flutter/material.dart';

import '../../../../core/ui/dash_style.dart';
import '../../../payments/models/payment.dart';

/// Medio de pago elegible: icono sobre la etiqueta.
class MedioDePagoTile extends StatelessWidget {
  final PaymentMethod medio;
  final IconData icono;
  final bool elegido;
  final VoidCallback onTap;

  const MedioDePagoTile({
    super.key,
    required this.medio,
    required this.icono,
    required this.elegido,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = elegido
        ? DashColors.orange
        : Colors.white.withValues(alpha: 0.85);
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: elegido,
      label: medio.etiqueta,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: elegido
                ? DashColors.orange.withValues(alpha: 0.12)
                : const Color(0xFF232323),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: elegido ? DashColors.orange : DashColors.line,
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icono, size: 22, color: color),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  medio.etiqueta,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
