import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_clases_logic.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

ClassSchedule _horario(
  String id,
  String hora, {
  List<int> dias = const [1, 2, 3, 4, 5, 6, 7],
  int cupo = 30,
}) => ClassSchedule(
  id: id,
  time: hora,
  instructor: 'Felipe Román',
  type: 'Muay Thai',
  capacity: cupo,
  daysOfWeek: dias,
  createdAt: DateTime(2026, 1, 1),
);

Booking _reserva(
  String id,
  BookingStatus status, {
  String nombre = 'Alumno Uno',
  bool confirmo = false,
}) => Booking(
  id: id,
  userId: 'u$id',
  userName: nombre,
  userEmail: '$id@a.cl',
  scheduleId: 's1',
  scheduleTime: '20:00',
  scheduleType: 'Muay Thai',
  instructor: 'Felipe Román',
  classDate: DateTime(2026, 12, 21),
  status: status,
  createdAt: DateTime(2026, 12, 1),
  userConfirmedAttendance: confirmo,
);

void main() {
  group('adminEstadoDeClase', () {
    final lunes = DateTime(2026, 12, 21);

    AdminClaseEstado estado(String hora, DateTime ahora, {bool susp = false}) =>
        adminEstadoDeClase(
          hora: hora,
          fecha: lunes,
          ahora: ahora,
          suspendida: susp,
        );

    test('hoy: completada, en curso y próxima según la hora', () {
      final ahora = DateTime(2026, 12, 21, 20, 3);
      expect(estado('07:00', ahora), AdminClaseEstado.completada);
      expect(estado('18:30', ahora), AdminClaseEstado.completada);
      expect(estado('20:00', ahora), AdminClaseEstado.enCurso);
      expect(estado('20:15', ahora), AdminClaseEstado.enCurso);
      expect(estado('21:00', ahora), AdminClaseEstado.proxima);
    });

    test('ventana en curso: desde 15 min antes hasta 1 h después', () {
      expect(
        estado('20:00', DateTime(2026, 12, 21, 19, 45)),
        AdminClaseEstado.proxima,
      );
      expect(
        estado('20:00', DateTime(2026, 12, 21, 19, 46)),
        AdminClaseEstado.enCurso,
      );
      expect(
        estado('20:00', DateTime(2026, 12, 21, 20, 59)),
        AdminClaseEstado.enCurso,
      );
      expect(
        estado('20:00', DateTime(2026, 12, 21, 21, 1)),
        AdminClaseEstado.completada,
      );
    });

    test('otro día: pasado completada, futuro próxima', () {
      expect(
        adminEstadoDeClase(
          hora: '20:00',
          fecha: DateTime(2026, 12, 20, 23, 59),
          ahora: DateTime(2026, 12, 21, 0, 5),
        ),
        AdminClaseEstado.completada,
      );
      expect(
        adminEstadoDeClase(
          hora: '07:00',
          fecha: DateTime(2026, 12, 22),
          ahora: DateTime(2026, 12, 21, 23, 0),
        ),
        AdminClaseEstado.proxima,
      );
    });

    test('suspendida prevalece sobre cualquier otro estado', () {
      expect(
        estado('20:00', DateTime(2026, 12, 21, 20, 3), susp: true),
        AdminClaseEstado.suspendida,
      );
      expect(
        estado('07:00', DateTime(2026, 12, 25), susp: true),
        AdminClaseEstado.suspendida,
      );
    });

    test('hora ilegible no revienta: próxima', () {
      expect(estado('', DateTime(2026, 12, 21, 10)), AdminClaseEstado.proxima);
    });

    test('etiquetas visibles', () {
      expect(AdminClaseEstado.enCurso.etiqueta, 'EN CURSO');
      expect(AdminClaseEstado.proxima.etiqueta, 'PRÓXIMA');
      expect(AdminClaseEstado.suspendida.etiqueta, 'SUSPENDIDA');
      expect(AdminClaseEstado.completada.etiqueta, 'COMPLETADA');
    });
  });

  test('adminHoraDisplay normaliza a 24 h con dos dígitos', () {
    expect(adminHoraDisplay('7:00'), '07:00');
    expect(adminHoraDisplay('18:30'), '18:30');
    expect(adminHoraDisplay('abc'), 'abc');
  });

  group('adminResumenDelDia', () {
    final horarios = [
      _horario('a', '07:00'),
      _horario('b', '08:00'),
      _horario('c', '09:30'),
      _horario('d', '15:00'),
      _horario('e', '18:30'),
      _horario('f', '20:00'),
    ];
    final fecha = DateTime(2026, 12, 21);
    final ahora = DateTime(2026, 12, 21, 20, 3);

    test('"5 de 6 completadas"', () {
      final r = adminResumenDelDia(
        horarios,
        suspendidas: const {},
        fecha: fecha,
        ahora: ahora,
      );
      expect(r.completadas, 5);
      expect(r.total, 6);
      expect(r.texto, '5 de 6 completadas');
    });

    test('las suspendidas no cuentan en el total', () {
      final r = adminResumenDelDia(
        horarios,
        suspendidas: const {'a', 'f'},
        fecha: fecha,
        ahora: ahora,
      );
      expect(r.completadas, 4);
      expect(r.total, 4);
      expect(r.texto, '4 de 4 completadas');
    });

    test('singular y vacío', () {
      expect(
        const AdminResumenDia(completadas: 0, total: 1).texto,
        '0 de 1 completada',
      );
      expect(const AdminResumenDia(completadas: 0, total: 0).texto, '');
      final todas = adminResumenDelDia(
        horarios,
        suspendidas: {for (final h in horarios) h.id!},
        fecha: fecha,
        ahora: ahora,
      );
      expect(todas.texto, '');
    });

    test('día futuro: ninguna completada', () {
      final r = adminResumenDelDia(
        horarios,
        suspendidas: const {},
        fecha: DateTime(2026, 12, 22),
        ahora: ahora,
      );
      expect(r.texto, '0 de 6 completadas');
    });
  });

  group('adminContarReservas', () {
    test('cuenta asistidos, por aprobar, inscritos vivos y total', () {
      final c = adminContarReservas([
        _reserva('1', BookingStatus.attended),
        _reserva('2', BookingStatus.attended),
        _reserva('3', BookingStatus.pendingApproval),
        _reserva('4', BookingStatus.confirmed),
        _reserva('5', BookingStatus.cancelled),
        _reserva('6', BookingStatus.noShow),
        _reserva('7', BookingStatus.rejected),
      ], cupo: 30);
      expect(c.asistieron, 2);
      expect(c.porAprobar, 1);
      expect(c.inscritos, 4);
      expect(c.totalReservas, 7);
      expect(c.texto, '2/30');
      expect(c.avance, closeTo(2 / 30, 1e-9));
    });

    test('sin reservas: 0/cupo y barra vacía', () {
      final c = adminContarReservas(const [], cupo: 30);
      expect(c.texto, '0/30');
      expect(c.avance, 0);
    });

    test('cupo 0 no divide por cero; el avance no pasa de 1', () {
      expect(adminContarReservas(const [], cupo: 0).avance, 0);
      final c = adminContarReservas([
        _reserva('1', BookingStatus.attended),
        _reserva('2', BookingStatus.attended),
      ], cupo: 1);
      expect(c.avance, 1);
    });
  });

  group('tira semanal', () {
    test('lunes de la semana', () {
      expect(
        adminLunesDeSemana(DateTime(2026, 12, 21)),
        DateTime(2026, 12, 21),
      );
      expect(
        adminLunesDeSemana(DateTime(2026, 12, 27)),
        DateTime(2026, 12, 21),
      );
      expect(
        adminLunesDeSemana(DateTime(2026, 12, 23, 18, 30)),
        DateTime(2026, 12, 21),
      );
      // Cruza de mes y de año.
      expect(adminLunesDeSemana(DateTime(2027, 1, 2)), DateTime(2026, 12, 28));
    });

    test('arma lunes a domingo con hoy marcado y el día elegido', () {
      final dias = adminArmarDiasTira(
        seleccionada: DateTime(2026, 12, 23),
        hoy: DateTime(2026, 12, 21, 20, 3),
      );
      expect(dias, hasLength(7));
      expect(dias.map((d) => d.date.day), [21, 22, 23, 24, 25, 26, 27]);
      expect(dias[0].label, 'HOY');
      expect(dias[0].today, isTrue);
      expect(dias[0].selected, isFalse);
      expect(dias[1].label, 'MAR');
      expect(dias[2].selected, isTrue);
      expect(dias.where((d) => d.selected), hasLength(1));
      expect(dias.where((d) => d.today), hasLength(1));
      expect(dias[6].label, 'DOM');
    });

    test('semana de otro mes/año', () {
      final dias = adminArmarDiasTira(
        seleccionada: DateTime(2027, 1, 1),
        hoy: DateTime(2026, 12, 21),
      );
      expect(dias.first.date, DateTime(2026, 12, 28));
      expect(dias.last.date, DateTime(2027, 1, 3));
      expect(dias.any((d) => d.today), isFalse);
    });

    test('sin horarios cargados nada se atenúa y todos llevan punto', () {
      final dias = adminArmarDiasTira(
        seleccionada: DateTime(2026, 12, 21),
        hoy: DateTime(2026, 12, 21),
      );
      expect(dias.any((d) => d.disabled), isFalse);
      expect(dias.every((d) => d.dots.length == 1), isTrue);
    });

    test('días sin clases salen atenuados y sin punto', () {
      // Clases de lunes a sábado; el 25/12 (viernes feriado) usa el horario
      // del sábado, así que sí tiene clases.
      final dias = adminArmarDiasTira(
        seleccionada: DateTime(2026, 12, 21),
        hoy: DateTime(2026, 12, 21),
        diasConClases: const {1, 2, 3, 4, 5, 6},
      );
      expect(dias.take(6).any((d) => d.disabled), isFalse);
      expect(dias[6].disabled, isTrue); // domingo
      expect(dias[6].dots, isEmpty);
    });

    test('un feriado entre semana toma el horario del sábado', () {
      // Solo hay clases los sábados: el viernes 25/12 (Navidad) las tiene.
      final dias = adminArmarDiasTira(
        seleccionada: DateTime(2026, 12, 21),
        hoy: DateTime(2026, 12, 21),
        diasConClases: const {6},
      );
      expect(dias[4].date.day, 25);
      expect(dias[4].disabled, isFalse);
      expect(dias[3].disabled, isTrue); // jueves 24 laboral
    });

    test('adminDiasConClases une los días de todos los horarios', () {
      expect(
        adminDiasConClases([
          _horario('a', '07:00', dias: const [1, 3]),
          _horario('b', '08:00', dias: const [3, 6]),
        ]),
        {1, 3, 6},
      );
      expect(adminDiasConClases(const []), isEmpty);
    });

    test('adminDiaConClases es null si no se sabe', () {
      expect(adminDiaConClases(DateTime(2026, 12, 21), null), isNull);
      expect(adminDiaConClases(DateTime(2026, 12, 21), {1}), isTrue);
      expect(adminDiaConClases(DateTime(2026, 12, 22), {1}), isFalse);
    });
  });

  group('adminEstadoDeReserva', () {
    test('asistió: verde y definitivo', () {
      final e = adminEstadoDeReserva(_reserva('1', BookingStatus.attended));
      expect(e.decidido, isTrue);
      expect(e.detalle, 'Asistió');
      expect(e.acento, DashColors.green);
    });

    test('por aprobar: ámbar, sin decidir', () {
      final e = adminEstadoDeReserva(
        _reserva('1', BookingStatus.pendingApproval),
      );
      expect(e.decidido, isFalse);
      expect(e.detalle, 'Confirmó por app — esperando aprobación');
      expect(e.acento, DashColors.amber);
    });

    test('rechazada, no asistió y cancelada son definitivas', () {
      for (final s in [
        BookingStatus.rejected,
        BookingStatus.noShow,
        BookingStatus.cancelled,
      ]) {
        expect(adminEstadoDeReserva(_reserva('1', s)).decidido, isTrue);
      }
      expect(
        adminEstadoDeReserva(_reserva('1', BookingStatus.rejected)).detalle,
        'Confirmación rechazada',
      );
      expect(
        adminEstadoDeReserva(_reserva('1', BookingStatus.noShow)).detalle,
        'No asistió',
      );
    });

    test('confirmada: distingue si el alumno confirmó o no', () {
      final sin = adminEstadoDeReserva(_reserva('1', BookingStatus.confirmed));
      final con = adminEstadoDeReserva(
        _reserva('1', BookingStatus.confirmed, confirmo: true),
      );
      expect(sin.decidido, isFalse);
      expect(sin.acento, isNull);
      expect(sin.detalle, 'Sin confirmar');
      expect(con.detalle, 'Confirmó asistencia');
    });
  });

  group('adminAccionDeDecision', () {
    test('confirmar siempre marca asistencia', () {
      for (final s in BookingStatus.values) {
        expect(
          adminAccionDeDecision(s, asistio: true),
          AdminAccionAsistencia.marcarAsistencia,
        );
      }
    });

    test(
      'rechazar: pendiente de aprobación -> rechaza; resto -> no asistió',
      () {
        expect(
          adminAccionDeDecision(BookingStatus.pendingApproval, asistio: false),
          AdminAccionAsistencia.rechazarConfirmacion,
        );
        expect(
          adminAccionDeDecision(BookingStatus.confirmed, asistio: false),
          AdminAccionAsistencia.marcarNoShow,
        );
      },
    );
  });

  test('adminHayPendientesDeDecision', () {
    expect(adminHayPendientesDeDecision(const []), isFalse);
    expect(
      adminHayPendientesDeDecision([
        _reserva('1', BookingStatus.attended),
        _reserva('2', BookingStatus.cancelled),
      ]),
      isFalse,
    );
    expect(
      adminHayPendientesDeDecision([
        _reserva('1', BookingStatus.attended),
        _reserva('2', BookingStatus.confirmed),
      ]),
      isTrue,
    );
    expect(
      adminHayPendientesDeDecision([
        _reserva('1', BookingStatus.pendingApproval),
      ]),
      isTrue,
    );
  });

  group('avatares', () {
    test('iniciales', () {
      expect(adminIniciales('Diego Merino'), 'DM');
      expect(adminIniciales('nicolás lizama castillo'), 'NL');
      expect(adminIniciales('Madonna'), 'M');
      expect(adminIniciales('   '), '?');
      expect(adminIniciales(''), '?');
    });

    test('color estable por nombre y dentro de la paleta', () {
      final a = adminColorAvatar('Diego Merino');
      expect(adminColorAvatar('Diego Merino'), a);
      expect(adminAvatarColores, contains(a));
      expect(adminAvatarColores, contains(adminColorAvatar('')));
    });
  });

  test('puntos de la tira son semitransparentes', () {
    final d = adminArmarDiasTira(
      seleccionada: DateTime(2026, 12, 21),
      hoy: DateTime(2026, 12, 21),
    ).first;
    expect(d.dots.single, isA<Color>());
    expect(d.dots.single.a, lessThan(1));
  });
}
