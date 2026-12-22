import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_qr_logic.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

ClassSchedule _clase(
  String hora,
  List<int> dias, {
  String tipo = 'Muay Thai',
}) => ClassSchedule(
  id: 'c$hora',
  time: hora,
  instructor: 'Instructor',
  type: tipo,
  daysOfWeek: dias,
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  group('adminQrPayload', () {
    test('es exactamente el contenido que valida el lector de check-in', () {
      expect(adminQrPayload, '{"type":"gym_checkin","gym":"Ayutthaya Camp"}');
      final data = jsonDecode(adminQrPayload) as Map<String, dynamic>;
      expect(data['type'], 'gym_checkin');
      expect(data['gym'], 'Ayutthaya Camp');
    });
  });

  group('adminQrClasesDeHoy', () {
    // Lunes 21/12/2026: día hábil normal.
    final lunes = DateTime(2026, 12, 21, 10);

    test('filtra por el día de la semana y ordena por hora', () {
      final clases = adminQrClasesDeHoy([
        _clase('20:00', [1, 2, 3]),
        _clase('07:00', [1]),
        _clase('09:30', [2]),
        _clase('18:30', [1, 5]),
      ], lunes);

      expect(clases.map((c) => c.time), ['07:00', '18:30', '20:00']);
    });

    test('sin clases ese día devuelve una lista vacía', () {
      expect(
        adminQrClasesDeHoy([
          _clase('07:00', [3]),
        ], lunes),
        isEmpty,
      );
    });

    test('un feriado de lunes a viernes usa el horario del sábado', () {
      // Viernes 25/12/2026 (Navidad).
      final navidad = DateTime(2026, 12, 25, 10);
      final clases = adminQrClasesDeHoy([
        _clase('09:00', [6]),
        _clase('18:00', [5]),
      ], navidad);

      expect(clases.map((c) => c.time), ['09:00']);
    });
  });

  group('adminQrFechaCorta', () {
    test('formatea "día dd/MM" en español sin depender del locale', () {
      expect(adminQrFechaCorta(DateTime(2026, 12, 21)), 'lunes 21/12');
      expect(adminQrFechaCorta(DateTime(2026, 3, 7)), 'sábado 07/03');
      expect(adminQrFechaCorta(DateTime(2026, 12, 20)), 'domingo 20/12');
    });
  });
}
