import 'package:flutter/material.dart';

import '../../../../core/ui/dash_style.dart';
import '../../../payments/models/payment.dart';

/// Medio de pago elegible: icono sobre la etiqueta.
///
/// Sin [onTap] queda apagado: se ve, pero no se puede elegir. Sirve para
/// mostrar un medio que todavía no existe; [nota] dice por qué en una
/// etiqueta sobre el borde ("Pronto").
class MedioDePagoTile extends StatelessWidget {
  final PaymentMethod medio;
  final IconData icono;
  final bool elegido;
  final VoidCallback? onTap;
  final String? nota;

  const MedioDePagoTile({
    super.key,
    required this.medio,
    required this.icono,
    required this.elegido,
    required this.onTap,
    this.nota,
  });

  @override
  Widget build(BuildContext context) {
    final apagado = onTap == null;
    final activo = elegido && !apagado;
    final color = apagado
        ? Colors.white.withValues(alpha: 0.32)
        : activo
        ? DashColors.orange
        : Colors.white.withValues(alpha: 0.85);

    final caja = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: apagado
            ? const Color(0xFF1B1B1B)
            : activo
            ? DashColors.orange.withValues(alpha: 0.12)
            : const Color(0xFF232323),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: activo ? DashColors.orange : DashColors.line,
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
    );

    return Semantics(
      button: true,
      enabled: !apagado,
      inMutuallyExclusiveGroup: true,
      checked: activo,
      label: nota == null
          ? medio.etiqueta
          : '${medio.etiqueta}, ${nota!.toLowerCase()}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: nota == null
            ? caja
            : Stack(
                clipBehavior: Clip.none,
                // passthrough: la caja conserva el ancho que le da la fila.
                fit: StackFit.passthrough,
                children: [
                  caja,
                  Positioned(top: -8, right: 8, child: _Nota(nota!)),
                ],
              ),
      ),
    );
  }
}

/// Etiqueta chica montada sobre el borde superior del medio de pago.
class _Nota extends StatelessWidget {
  final String texto;

  const _Nota(this.texto);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 2, 7, 2),
      decoration: BoxDecoration(
        // Opaco: tapa el borde de la caja que queda debajo.
        color: const Color(0xFF2B1D12),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: DashColors.orange.withValues(alpha: 0.5)),
      ),
      child: Text(
        texto.toUpperCase(),
        maxLines: 1,
        softWrap: false,
        style: dashDisplay(
          size: 11,
          color: DashColors.orangeSoft,
          letterSpacing: 1.1,
          height: 1.1,
        ),
      ),
    );
  }
}
