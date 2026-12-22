import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/notifications/notificaciones_logic.dart';

final _now = DateTime(2026, 12, 22, 10, 30);

Booking _reserva({
  String instructor = 'Felipe Román',
  String hora = '19:00',
  DateTime? clase,
  DateTime? creada,
}) => Booking(
  id: 'b',
  userId: 'u1',
  userName: 'Diego Merino',
  userEmail: 'diego@test.cl',
  scheduleId: 's1',
  scheduleTime: hora,
  scheduleType: 'Muay Thai',
  instructor: instructor,
  classDate: clase ?? DateTime(2026, 12, 22),
  createdAt: creada ?? _now,
);

void main() {
  group('nuevas', () {
    test('compara contra la última vez que se abrió la campana', () {
      final visto = _now.subtract(const Duration(hours: 1));
      final fechas = [
        _now.subtract(const Duration(minutes: 5)),
        _now.subtract(const Duration(minutes: 59)),
        _now.subtract(const Duration(hours: 2)),
        null,
      ];
      expect(contarNotificacionesNuevas(fechas, visto, _now), 2);
    });

    test('si nunca se abrió, solo cuenta la última semana', () {
      final fechas = [
        _now.subtract(const Duration(days: 1)),
        _now.subtract(const Duration(days: 6)),
        _now.subtract(const Duration(days: 8)),
      ];
      expect(contarNotificacionesNuevas(fechas, null, _now), 2);
    });

    test('marcaDeVisto cubre avisos con hora de servidor adelantada', () {
      final adelantado = _now.add(const Duration(minutes: 3));
      expect(marcaDeVisto([null, _now], _now), _now);
      final marca = marcaDeVisto([_now, adelantado], _now);
      expect(marca, adelantado);
      expect(esNotificacionNueva(adelantado, marca, _now), isFalse);
    });
  });

  test('inscripcionesPara filtra por instructor y ordena por reciente', () {
    final vieja = _reserva(creada: _now.subtract(const Duration(days: 2)));
    final nueva = _reserva(creada: _now);
    final ajena = _reserva(instructor: 'Francisco Poveda');

    expect(inscripcionesPara([vieja, ajena, nueva]), hasLength(3));
    expect(
      inscripcionesPara([vieja, ajena, nueva], soloInstructor: 'Felipe Román'),
      [nueva, vieja],
    );
  });

  test('las que agregó un admin al pasar lista no se avisan', () {
    expect(
      inscripcionesPara([_reserva().copyWith(addedBy: 'admin1')]),
      isEmpty,
    );
  });

  test('haceCuanto', () {
    String hace(Duration d) => haceCuanto(_now.subtract(d), _now);
    expect(hace(const Duration(seconds: 20)), 'ahora');
    expect(hace(const Duration(minutes: 5)), 'hace 5 min');
    expect(hace(const Duration(hours: 3)), 'hace 3 h');
    expect(hace(const Duration(hours: 25)), 'ayer');
    expect(hace(const Duration(days: 4)), 'hace 4 días');
    expect(haceCuanto(DateTime(2026, 11, 3), _now), '03/11/2026');
    // Reloj del teléfono atrasado respecto del servidor.
    expect(hace(const Duration(minutes: -2)), 'ahora');
  });

  test('etiquetaDiaNotificacion usa días de calendario', () {
    expect(etiquetaDiaNotificacion(DateTime(2026, 12, 22, 0, 5), _now), 'Hoy');
    expect(
      etiquetaDiaNotificacion(DateTime(2026, 12, 21, 23, 50), _now),
      'Ayer',
    );
    expect(
      etiquetaDiaNotificacion(DateTime(2026, 12, 14, 9), _now),
      'Lunes 14 de diciembre',
    );
  });

  test('detalleClaseInscripcion', () {
    expect(
      detalleClaseInscripcion(_reserva(hora: '7:00')),
      'Muay Thai · mar 22 dic · 07:00',
    );
  });
}
