import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/growth/domain/services/streak_service.dart';

void main() {
  // Miércoles 2026-12-16. Su semana: lunes 14 a domingo 20.
  final ahora = DateTime(2026, 12, 16, 18, 30);

  group('StreakService.inicioDeSemana', () {
    test('devuelve el lunes 00:00 de la semana', () {
      expect(
        StreakService.inicioDeSemana(DateTime(2026, 12, 16, 23, 59)),
        DateTime(2026, 12, 14),
      );
      expect(
        StreakService.inicioDeSemana(DateTime(2026, 12, 14)),
        DateTime(2026, 12, 14),
      );
      expect(
        StreakService.inicioDeSemana(DateTime(2026, 12, 20, 1)),
        DateTime(2026, 12, 14),
      );
    });
  });

  group('StreakService.rachaSemanas', () {
    test('sin clases la racha es 0', () {
      expect(StreakService.rachaSemanas(const [], ahora: ahora), 0);
    });

    test('una clase esta semana da racha 1', () {
      expect(
        StreakService.rachaSemanas([DateTime(2026, 12, 15)], ahora: ahora),
        1,
      );
    });

    test('semanas consecutivas suman', () {
      final fechas = [
        DateTime(2026, 12, 15), // semana en curso
        DateTime(2026, 12, 9), //  semana -1
        DateTime(2026, 12, 1), //  semana -2
      ];
      expect(StreakService.rachaSemanas(fechas, ahora: ahora), 3);
    });

    test('la semana en curso sin clase aún no rompe la racha', () {
      final fechas = [
        DateTime(2026, 12, 9), // semana -1
        DateTime(2026, 12, 1), // semana -2
      ];
      expect(StreakService.rachaSemanas(fechas, ahora: ahora), 2);
    });

    test('un hueco de una semana completa rompe la racha', () {
      final fechas = [
        DateTime(2026, 12, 15), // semana en curso
        DateTime(2026, 12, 1), //  semana -2 (falta la -1)
      ];
      expect(StreakService.rachaSemanas(fechas, ahora: ahora), 1);
    });

    test('varias clases en la misma semana cuentan como una', () {
      final fechas = [
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 16),
      ];
      expect(StreakService.rachaSemanas(fechas, ahora: ahora), 1);
    });

    test('cruce de año: semanas consecutivas entre diciembre y enero', () {
      // Lunes 2026-12-28 a domingo 2027-01-03 es UNA semana.
      final enero = DateTime(2027, 1, 6); // miércoles, semana del 4 de enero
      final fechas = [
        DateTime(2027, 1, 5), //  semana en curso
        DateTime(2026, 12, 30), // semana anterior (cruza el año)
        DateTime(2026, 12, 22), // semana -2
      ];
      expect(StreakService.rachaSemanas(fechas, ahora: enero), 3);
    });

    test('solo clases antiguas con hueco hasta hoy: racha 0', () {
      final fechas = [DateTime(2026, 11, 2)];
      expect(StreakService.rachaSemanas(fechas, ahora: ahora), 0);
    });
  });
}
