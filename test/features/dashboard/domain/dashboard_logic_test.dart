import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/dashboard/domain/dashboard_logic.dart';

// Jueves 2026-12-17 a las 18:00.
final _now = DateTime(2026, 12, 17, 18, 0);

Booking _b(
  String time,
  DateTime date, {
  BookingStatus status = BookingStatus.confirmed,
  bool confirmada = false,
}) {
  return Booking(
    userId: 'u1',
    userName: 'Alumno',
    userEmail: 'a@a.cl',
    scheduleId: 's-$time',
    scheduleTime: time,
    scheduleType: 'Muay Thai',
    instructor: 'Profe',
    classDate: DateTime(date.year, date.month, date.day),
    status: status,
    createdAt: DateTime(2026, 12, 1),
    userConfirmedAttendance: confirmada,
  );
}

void main() {
  group('agendaDeHoy', () {
    test('destaca la primera clase de hoy que aún no cierra su ventana', () {
      final clases = [_b('19:00', _now), _b('07:00', _now), _b('20:30', _now)];
      final agenda = agendaDeHoy(clases, _now);
      // 07:00 ya cerró (07:00 + 90 + 15 min), 19:00 sigue vigente.
      expect(agenda.destacada?.scheduleTime, '19:00');
      expect(agenda.resto.map((b) => b.scheduleTime), ['07:00', '20:30']);
    });

    test('una clase ya terminada no se destaca', () {
      final agenda = agendaDeHoy([_b('07:00', _now)], _now);
      expect(agenda.destacada, isNull);
      expect(agenda.resto, hasLength(1));
    });

    test(
      'una clase confirmada por el alumno sigue destacada en su ventana',
      () {
        final agenda = agendaDeHoy([
          _b(
            '17:30',
            _now,
            confirmada: true,
            status: BookingStatus.pendingApproval,
          ),
        ], _now);
        expect(agenda.destacada?.scheduleTime, '17:30');
      },
    );

    test('ignora canceladas y clases de otros días', () {
      final clases = [
        _b('19:00', _now, status: BookingStatus.cancelled),
        _b('19:00', _now.add(const Duration(days: 1))),
      ];
      final agenda = agendaDeHoy(clases, _now);
      expect(agenda.destacada, isNull);
      expect(agenda.resto, isEmpty);
    });

    test('la primera clase del día dura 60 min y cierra antes', () {
      // 17:00 como primera clase: cierra a las 18:15 -> ya vigente a las 18:00.
      // Como NO primera (90 min): cierra a las 18:45 -> también vigente.
      // Con 16:30 como primera: cierra 17:45 -> cerrada a las 18:00.
      final agenda = agendaDeHoy(
        [_b('16:30', _now)],
        _now,
        horariosHoy: const ['16:30', '19:00'],
      );
      expect(agenda.destacada, isNull);
    });
  });

  group('proximaClase', () {
    test('elige la más cercana de días posteriores', () {
      final clases = [
        _b('19:00', _now.add(const Duration(days: 3))),
        _b('07:00', _now.add(const Duration(days: 1))),
        _b('19:00', _now),
      ];
      final prox = proximaClase(clases, _now);
      expect(prox?.scheduleTime, '07:00');
      expect(prox?.classDate, DateTime(2026, 12, 18));
    });

    test('null si no hay clases futuras agendadas', () {
      final clases = [
        _b(
          '07:00',
          _now.add(const Duration(days: 1)),
          status: BookingStatus.cancelled,
        ),
      ];
      expect(proximaClase(clases, _now), isNull);
    });
  });

  group('semanaActual', () {
    test('empieza el lunes y marca hoy', () {
      final semana = semanaActual(const [], _now);
      expect(semana, hasLength(7));
      expect(semana.first.fecha, DateTime(2026, 12, 14));
      expect(semana.last.fecha, DateTime(2026, 12, 20));
      expect(semana.where((d) => d.esHoy).single.fecha, DateTime(2026, 12, 17));
      expect(semana.map((d) => d.letra).join(), 'LMMJVSD');
    });

    test('asistida > agendada > perdida y canceladas no cuentan', () {
      final clases = [
        _b('07:00', DateTime(2026, 12, 14), status: BookingStatus.attended),
        _b('19:00', DateTime(2026, 12, 14), status: BookingStatus.noShow),
        _b('19:00', DateTime(2026, 12, 15), status: BookingStatus.noShow),
        _b('19:00', DateTime(2026, 12, 16), status: BookingStatus.cancelled),
        _b('19:00', DateTime(2026, 12, 18)),
      ];
      final s = semanaActual(clases, _now);
      expect(s[0].estado, EstadoDia.asistida);
      expect(s[1].estado, EstadoDia.perdida);
      expect(s[2].estado, EstadoDia.ninguno);
      expect(s[4].estado, EstadoDia.agendada);
    });

    test('confirmada de un día pasado sin confirmar cuenta como perdida', () {
      final s = semanaActual([_b('19:00', DateTime(2026, 12, 15))], _now);
      expect(s[1].estado, EstadoDia.perdida);
    });
  });

  group('formato', () {
    test('cuentaRegresiva', () {
      expect(cuentaRegresiva(const Duration(minutes: 84)), '1 H 24 MIN');
      expect(cuentaRegresiva(const Duration(minutes: 35)), '35 MIN');
      expect(cuentaRegresiva(const Duration(hours: 2)), '2 H');
      expect(cuentaRegresiva(Duration.zero), 'AHORA');
    });

    test('etiquetaFecha', () {
      expect(etiquetaFecha(DateTime(2026, 12, 18), _now), 'MAÑANA');
      expect(etiquetaFecha(DateTime(2026, 12, 25), _now), 'VIE 25 DIC');
    });

    test('horaCorta', () {
      expect(horaCorta('7:00'), '07:00');
      expect(horaCorta('19:30'), '19:30');
    });
  });
}
