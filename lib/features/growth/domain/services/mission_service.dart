/// Misiones semanales v1: fijas en código, derivadas del número de clases
/// asistidas en la semana en curso (lunes-domingo local).
library;

import 'streak_service.dart';

class Mission {
  final String emoji;
  final String nombre;
  final int objetivo;

  /// Clases de la semana recortadas al objetivo (para pintar "2/3").
  final int progreso;

  const Mission({
    required this.emoji,
    required this.nombre,
    required this.objetivo,
    required this.progreso,
  });

  bool get completada => progreso >= objetivo;
}

class MissionService {
  MissionService._();

  static const _definiciones = [
    (emoji: '🥊', nombre: 'Primer golpe', objetivo: 1),
    (emoji: '⚡', nombre: 'Doble sesión', objetivo: 2),
    (emoji: '🔥', nombre: 'Imparable', objetivo: 3),
  ];

  /// Estado de las 3 misiones para la semana de [ahora].
  static List<Mission> misionesDeLaSemana(
    List<DateTime> asistencias, {
    DateTime? ahora,
  }) {
    final hoy = ahora ?? DateTime.now();
    final semana = StreakService.inicioDeSemana(hoy);
    final clasesEstaSemana = asistencias
        .where((f) => StreakService.inicioDeSemana(f) == semana)
        .length;

    return [
      for (final d in _definiciones)
        Mission(
          emoji: d.emoji,
          nombre: d.nombre,
          objetivo: d.objetivo,
          progreso: clasesEstaSemana.clamp(0, d.objetivo),
        ),
    ];
  }

  /// Total histórico de misiones cumplidas: por cada semana del historial,
  /// 1 clase → 1 misión, 2 → 2, 3 o más → 3 (incluye la semana en curso).
  static int misionesHistoricas(List<DateTime> asistencias) {
    final porSemana = <DateTime, int>{};
    for (final f in asistencias) {
      final semana = StreakService.inicioDeSemana(f);
      porSemana[semana] = (porSemana[semana] ?? 0) + 1;
    }
    var total = 0;
    for (final clases in porSemana.values) {
      total += clases.clamp(0, 3);
    }
    return total;
  }
}
