import 'package:flutter/material.dart';

import '../../../../core/services/ranking_service.dart';

/// Nombre del rango en grande con glow del color del tier + cuántas clases
/// faltan para la siguiente división.
class RankProgressCard extends StatelessWidget {
  final MuayThaiRank rango;
  final MuayThaiRank? siguiente;
  final int clasesParaSiguiente;
  final Color colorTier;

  const RankProgressCard({
    super.key,
    required this.rango,
    required this.siguiente,
    required this.clasesParaSiguiente,
    required this.colorTier,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          rango.nombre.toUpperCase(),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w900,
            letterSpacing: 4,
            color: Colors.white,
            shadows: [
              Shadow(color: colorTier.withValues(alpha: 0.9), blurRadius: 18),
              Shadow(color: colorTier.withValues(alpha: 0.45), blurRadius: 48),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          siguiente == null
              ? 'Rango máximo alcanzado 🏆'
              : '$clasesParaSiguiente ${clasesParaSiguiente == 1 ? "clase" : "clases"} para ${siguiente!.nombre}',
          style: TextStyle(
            fontSize: 13.5,
            color: Colors.white.withValues(alpha: 0.65),
          ),
        ),
      ],
    );
  }
}
