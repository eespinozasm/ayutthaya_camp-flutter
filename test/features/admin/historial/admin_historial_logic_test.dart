import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/services/ranking_service.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_historial_logic.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';

Booking _b({
  required DateTime date,
  String time = '19:00',
  BookingStatus status = BookingStatus.confirmed,
  String instructor = '',
}) {
  return Booking(
    userId: 'u1',
    userName: 'Alumno',
    userEmail: 'alumno@example.com',
    scheduleId: 's1',
    scheduleTime: time,
    scheduleType: 'Muay Thai',
    instructor: instructor,
    classDate: date,
    status: status,
    createdAt: DateTime(2026, 1, 1),
  );
}

List<Booking> _many(int n, BookingStatus status) => [
  for (var i = 0; i < n; i++)
    _b(date: DateTime(2026, 1, 1 + i), status: status),
];

void main() {
  group('horaHHmm', () {
    test('mantiene HH:mm y completa el cero inicial', () {
      expect(horaHHmm('07:00'), '07:00');
      expect(horaHHmm('19:30'), '19:30');
      expect(horaHHmm('7:00'), '07:00');
    });

    test('convierte formato de 12 horas a 24 horas', () {
      expect(horaHHmm('7:00 PM'), '19:00');
      expect(horaHHmm('07:15 am'), '07:15');
      expect(horaHHmm('12:00 PM'), '12:00');
      expect(horaHHmm('12:30 AM'), '00:30');
    });

    test('devuelve el texto original si no lo reconoce', () {
      expect(horaHHmm('mediodía'), 'mediodía');
      expect(horaHHmm(''), '');
      expect(horaHHmm('25:00'), '25:00');
    });
  });

  group('estadoDeReserva', () {
    final ahora = DateTime(2026, 12, 21, 10);

    test('mapea los estados definitivos', () {
      expect(
        estadoDeReserva(_b(date: ahora, status: BookingStatus.attended)),
        HistorialEstado.asistio,
      );
      expect(
        estadoDeReserva(_b(date: ahora, status: BookingStatus.noShow)),
        HistorialEstado.noAsistio,
      );
      expect(
        estadoDeReserva(_b(date: ahora, status: BookingStatus.rejected)),
        HistorialEstado.rechazada,
      );
      expect(
        estadoDeReserva(_b(date: ahora, status: BookingStatus.pendingApproval)),
        HistorialEstado.porAprobar,
      );
      expect(
        estadoDeReserva(_b(date: ahora, status: BookingStatus.cancelled)),
        HistorialEstado.cancelada,
      );
    });

    test('confirmada en un día pasado queda sin resolver', () {
      final b = _b(date: DateTime(2026, 12, 20));
      expect(estadoDeReserva(b, now: ahora), HistorialEstado.sinResolver);
    });

    test('confirmada hoy o en el futuro es agendada', () {
      expect(
        estadoDeReserva(_b(date: DateTime(2026, 12, 21)), now: ahora),
        HistorialEstado.agendada,
      );
      expect(
        estadoDeReserva(_b(date: DateTime(2026, 12, 22)), now: ahora),
        HistorialEstado.agendada,
      );
    });

    test('las etiquetas son las del diseño', () {
      expect(HistorialEstado.asistio.label, 'Asistió');
      expect(HistorialEstado.noAsistio.label, 'No asistió');
      expect(HistorialEstado.rechazada.label, 'Rechazada');
      expect(HistorialEstado.porAprobar.label, 'Por aprobar');
      expect(HistorialEstado.cancelada.label, 'Cancelada');
      expect(HistorialEstado.sinResolver.label, 'Sin resolver');
      expect(HistorialEstado.agendada.label, 'Agendada');
    });
  });

  group('ordenarReservasHistorial', () {
    test('más reciente primero, por fecha y luego por hora', () {
      final a = _b(date: DateTime(2026, 12, 10), time: '19:00');
      final b = _b(date: DateTime(2026, 12, 18), time: '07:00');
      final c = _b(date: DateTime(2026, 12, 18), time: '18:30');
      final d = _b(date: DateTime(2026, 11, 27), time: '18:30');

      final orden = ordenarReservasHistorial([a, b, c, d]);

      expect(orden, [c, b, a, d]);
    });

    test('compara horas normalizadas y no muta la entrada', () {
      final manana = _b(date: DateTime(2026, 12, 1), time: '7:00');
      final noche = _b(date: DateTime(2026, 12, 1), time: '19:00');
      final entrada = [manana, noche];

      final orden = ordenarReservasHistorial(entrada);

      expect(orden, [noche, manana]);
      expect(entrada, [manana, noche]);
    });
  });

  group('resumirHistorial', () {
    test('sin reservas: todo en cero y rango inicial', () {
      final r = resumirHistorial(const []);

      expect(r.total, 0);
      expect(r.asistidas, 0);
      expect(r.noAsistidas, 0);
      expect(r.pendientes, 0);
      expect(r.rango.nombre, 'Nak Rian IV');
      expect(r.progreso, 0);
      expect(r.clasesValidas, 0);
    });

    test('no asistió suma no-show y rechazadas; canceladas no cuentan', () {
      final r = resumirHistorial([
        ..._many(3, BookingStatus.attended),
        ..._many(2, BookingStatus.noShow),
        ..._many(1, BookingStatus.rejected),
        ..._many(2, BookingStatus.pendingApproval),
        ..._many(4, BookingStatus.cancelled),
        ..._many(1, BookingStatus.confirmed),
      ]);

      expect(r.total, 13);
      expect(r.asistidas, 3);
      expect(r.noAsistidas, 3);
      expect(r.pendientes, 2);
    });

    test('el rango y el progreso salen de las clases asistidas', () {
      // 9 asistidas con 8 por división: Nak Rian III, 1 de 8 en la división.
      final r = resumirHistorial(_many(9, BookingStatus.attended));

      expect(r.rango, RankingService.rangoDesdeClases(9));
      expect(r.rango.nombre, 'Nak Rian III');
      expect(r.progreso, closeTo(1 / RankingService.clasesPorDivision, 1e-9));
    });

    test('en el rango máximo la barra queda llena', () {
      final r = resumirHistorial(
        _many(RankingService.clasesPorDivision * 20, BookingStatus.attended),
      );

      expect(r.rango.esMaximo, isTrue);
      expect(r.progreso, 1);
    });
  });

  group('agruparReservasPorMes', () {
    test('agrupa por mes con el más reciente primero', () {
      final dic18 = _b(date: DateTime(2026, 12, 18));
      final dic11 = _b(date: DateTime(2026, 12, 11));
      final nov27 = _b(date: DateTime(2026, 11, 27));
      final dic2025 = _b(date: DateTime(2025, 12, 30));

      final grupos = agruparReservasPorMes([nov27, dic11, dic2025, dic18]);

      expect(grupos.map((g) => g.titulo), [
        'Diciembre 2026',
        'Noviembre 2026',
        'Diciembre 2025',
      ]);
      expect(grupos[0].reservas, [dic11, dic18]);
      expect(grupos[1].reservas, [nov27]);
    });

    test('sin reservas no hay grupos', () {
      expect(agruparReservasPorMes(const []), isEmpty);
    });

    test('tituloMesHistorial capitaliza el mes', () {
      expect(tituloMesHistorial(2026, 1), 'Enero 2026');
      expect(tituloMesHistorial(2026, 9), 'Septiembre 2026');
    });
  });
}
