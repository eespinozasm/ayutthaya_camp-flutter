import 'package:flutter/material.dart';

/// Card de racha: semanas consecutivas entrenando.
class StreakCard extends StatelessWidget {
  final int semanas;

  const StreakCard({super.key, required this.semanas});

  @override
  Widget build(BuildContext context) {
    final activa = semanas > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: activa
              ? const Color(0xFFFF6A00).withValues(alpha: 0.5)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        children: [
          Text('🔥', style: TextStyle(fontSize: activa ? 28 : 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activa
                      ? '$semanas ${semanas == 1 ? "semana" : "semanas"} entrenando'
                      : 'Sin racha activa',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  activa
                      ? 'Entrena esta semana para mantenerla'
                      : 'Asiste a una clase para encenderla',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 12.5,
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
