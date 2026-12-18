import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/growth/domain/services/mission_service.dart';

void main() {
  // Miércoles 2026-12-16; su semana es lunes 14 – domingo 20.
  final ahora = DateTime(2026, 12, 16, 18, 30);

  group('MissionService.misionesDeLaSemana', () {
    test('sin clases: 3 misiones en 0, ninguna completada', () {
      final m = MissionService.misionesDeLaSemana(const [], ahora: ahora);
      expect(m.length, 3);
      expect(m.map((x) => x.nombre), [
        'Primer golpe',
        'Doble sesión',
        'Imparable',
      ]);
      expect(m.every((x) => x.progreso == 0 && !x.completada), isTrue);
    });

    test('1 clase esta semana completa Primer golpe', () {
      final m = MissionService.misionesDeLaSemana(
        [DateTime(2026, 12, 15)],
        ahora: ahora,
      );
      expect(m[0].completada, isTrue);
      expect(m[1].completada, isFalse);
      expect(m[1].progreso, 1);
      expect(m[2].completada, isFalse);
    });

    test('3 clases esta semana completan las tres', () {
      final m = MissionService.misionesDeLaSemana(
        [
          DateTime(2026, 12, 14),
          DateTime(2026, 12, 15),
          DateTime(2026, 12, 16),
        ],
        ahora: ahora,
      );
      expect(m.every((x) => x.completada), isTrue);
      expect(m[2].progreso, 3);
    });

    test('el progreso se recorta al objetivo (4 clases → 3/3)', () {
      final m = MissionService.misionesDeLaSemana(
        List.generate(4, (i) => DateTime(2026, 12, 14 + i)),
        ahora: ahora,
      );
      expect(m[2].progreso, 3);
    });

    test('las clases de otra semana no cuentan', () {
      final m = MissionService.misionesDeLaSemana(
        [DateTime(2026, 12, 9)],
        ahora: ahora,
      );
      expect(m[0].progreso, 0);
    });
  });

  group('MissionService.misionesHistoricas', () {
    test('sin clases: 0', () {
      expect(MissionService.misionesHistoricas(const []), 0);
    });

    test('semana con 1 clase aporta 1; con 2, 2; con 3+, 3', () {
      final fechas = [
        // Semana del 1 de dic: 1 clase → 1 misión
        DateTime(2026, 12, 1),
        // Semana del 7 de dic: 2 clases → 2 misiones
        DateTime(2026, 12, 7),
        DateTime(2026, 12, 9),
        // Semana del 14 de dic: 4 clases → 3 misiones (tope)
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 16),
        DateTime(2026, 12, 17),
      ];
      expect(MissionService.misionesHistoricas(fechas), 6);
    });
  });
}
