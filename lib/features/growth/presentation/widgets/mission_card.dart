import 'package:flutter/material.dart';

import '../../domain/services/mission_service.dart';

/// Card de una misión semanal. Completada: borde y check dorados.
class MissionCard extends StatelessWidget {
  final Mission mision;

  const MissionCard({super.key, required this.mision});

  static const _dorado = Color(0xFFD4AF37);

  @override
  Widget build(BuildContext context) {
    final completada = mision.completada;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: completada
              ? _dorado.withValues(alpha: 0.7)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        children: [
          Text(mision.emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              mision.nombre,
              style: TextStyle(
                color: completada
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.85),
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '${mision.progreso}/${mision.objetivo}',
            style: TextStyle(
              color: completada
                  ? _dorado
                  : Colors.white.withValues(alpha: 0.5),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (completada) ...[
            const SizedBox(width: 8),
            const Icon(Icons.check_circle, color: _dorado, size: 20),
          ],
        ],
      ),
    );
  }
}
