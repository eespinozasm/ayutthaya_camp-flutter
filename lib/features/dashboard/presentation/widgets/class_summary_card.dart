import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';

/// Resumen acumulado de clases en una sola tarjeta sobria: el color queda
/// reducido a un punto y los ceros se apagan en vez de alarmar.
class ClassSummaryCard extends StatelessWidget {
  final int asistidas;
  final int agendadas;
  final int noAsistidas;
  final VoidCallback? onVerHistorial;

  const ClassSummaryCard({
    super.key,
    required this.asistidas,
    required this.agendadas,
    required this.noAsistidas,
    this.onVerHistorial,
  });

  @override
  Widget build(BuildContext context) {
    return DashCard(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 14),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const DashLabel('Tus clases'),
                if (onVerHistorial != null)
                  GestureDetector(
                    onTap: onVerHistorial,
                    child: const Text(
                      'Ver historial',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: DashColors.orange,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              children: [
                _Cifra(
                  valor: asistidas,
                  etiqueta: 'Asistidas',
                  punto: DashColors.green,
                ),
                _Divisor(),
                _Cifra(
                  valor: agendadas,
                  etiqueta: 'Agendadas',
                  punto: DashColors.amber,
                ),
                _Divisor(),
                _Cifra(
                  valor: noAsistidas,
                  etiqueta: 'No asistidas',
                  punto: DashColors.red,
                  atenuada: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Divisor extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      margin: const EdgeInsets.symmetric(vertical: 8),
      color: DashColors.line,
    );
  }
}

class _Cifra extends StatelessWidget {
  final int valor;
  final String etiqueta;
  final Color punto;

  /// Cifra secundaria: se muestra más tenue aunque no sea cero.
  final bool atenuada;

  const _Cifra({
    required this.valor,
    required this.etiqueta,
    required this.punto,
    this.atenuada = false,
  });

  @override
  Widget build(BuildContext context) {
    final cero = valor == 0;
    final colorNumero = cero
        ? Colors.white.withValues(alpha: 0.28)
        : (atenuada ? Colors.white.withValues(alpha: 0.5) : Colors.white);
    final colorPunto = cero ? Colors.white.withValues(alpha: 0.25) : punto;

    return Expanded(
      child: Column(
        children: [
          Text('$valor', style: dashDisplay(size: 46, color: colorNumero)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: colorPunto,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: DashColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
