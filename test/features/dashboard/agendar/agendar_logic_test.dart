import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/agendar_logic.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

ClassSchedule _clase(
  String time, {
  List<int> dias = const [1, 2, 3, 4, 5, 6, 7],
  String id = 's',
}) => ClassSchedule(
  id: '$id-$time',
  time: time,
  instructor: 'Francisco Poveda',
  type: 'Muay Thai',
  daysOfWeek: dias,
  createdAt: DateTime(2026, 1, 1),
);

Booking _reserva(DateTime dia, BookingStatus status) => Booking(
  userId: 'u1',
  userName: 'Alumno',
  userEmail: 'a@a.cl',
  scheduleId: 's1',
  scheduleTime: '07:00',
  scheduleType: 'Muay Thai',
  instructor: 'Francisco Poveda',
  classDate: dia,
  status: status,
  createdAt: DateTime(2026, 12, 1),
);

void main() {
  group('franjas', () {
    test('límites: 11:59 mañana, 12:00 tarde, 18:59 tarde, 19:00 noche', () {
      expect(franjaDeHora('00:00'), FranjaClase.manana);
      expect(franjaDeHora('7:00'), FranjaClase.manana);
      expect(franjaDeHora('11:59'), FranjaClase.manana);
      expect(franjaDeHora('12:00'), FranjaClase.tarde);
      expect(franjaDeHora('18:59'), FranjaClase.tarde);
      expect(franjaDeHora('19:00'), FranjaClase.noche);
      expect(franjaDeHora('23:59'), FranjaClase.noche);
    });

    test('etiquetas en español', () {
      expect(etiquetaFranja(FranjaClase.manana), 'Mañana');
      expect(etiquetaFranja(FranjaClase.tarde), 'Tarde');
      expect(etiquetaFranja(FranjaClase.noche), 'Noche');
    });

    test('agrupa por franja, ordena por hora y omite franjas vacías', () {
      final grupos = agruparPorFranja([
        _clase('19:30'),
        _clase('07:00'),
        _clase('18:00'),
        _clase('12:30'),
      ]);

      expect(grupos.map((g) => g.franja), [
        FranjaClase.manana,
        FranjaClase.tarde,
        FranjaClase.noche,
      ]);
      expect(grupos[0].clases.map((c) => c.time), ['07:00']);
      expect(grupos[1].clases.map((c) => c.time), ['12:30', '18:00']);
      expect(grupos[2].clases.map((c) => c.time), ['19:30']);
    });

    test('sin clases de tarde no aparece el grupo Tarde', () {
      final grupos = agruparPorFranja([_clase('07:00'), _clase('20:00')]);
      expect(grupos.map((g) => g.franja), [
        FranjaClase.manana,
        FranjaClase.noche,
      ]);
    });

    test('lista vacía no produce grupos', () {
      expect(agruparPorFranja([]), isEmpty);
    });

    test('horas iguales conservan el orden de entrada', () {
      final a = _clase('08:00', id: 'a');
      final b = _clase('08:00', id: 'b');
      final c = _clase('08:00', id: 'c');
      final grupos = agruparPorFranja([b, c, a]);
      expect(grupos.single.clases.map((x) => x.id), [b.id, c.id, a.id]);
    });

    test('una hora ilegible no rompe el agrupado', () {
      final grupos = agruparPorFranja([_clase(''), _clase('20:00')]);
      expect(grupos.length, 2);
      expect(grupos.first.franja, FranjaClase.manana);
    });
  });

  group('duración', () {
    const horarios = ['12:30', '07:00', '18:00', '19:30'];

    test('la primera clase del día dura 60 min', () {
      expect(duracionClaseMin('07:00', horarios), 60);
      expect(textoDuracion(duracionClaseMin('07:00', horarios)), '60 MIN');
    });

    test('las demás duran 90 min', () {
      for (final h in ['12:30', '18:00', '19:30']) {
        expect(duracionClaseMin(h, horarios), 90);
      }
      expect(textoDuracion(90), '90 MIN');
    });

    test('con "7:00" sin cero inicial también es la primera', () {
      expect(duracionClaseMin('7:00', const ['7:00', '19:00']), 60);
    });

    test('sin horarios cargados asume 90 min', () {
      expect(duracionClaseMin('07:00', const []), 90);
    });
  });

  group('cupos', () {
    test('muchos cupos: texto verde y barra proporcional', () {
      final c = cuposInfo(capacidad: 30, inscritos: 0);
      expect(c.texto, '30 cupos');
      expect(c.nivel, NivelCupos.ok);
      expect(c.fraccion, 1);

      final d = cuposInfo(capacidad: 30, inscritos: 12);
      expect(d.texto, '18 cupos');
      expect(d.fraccion, closeTo(0.6, 1e-9));
    });

    test('6 cupos todavía es normal; 5 o menos son los últimos', () {
      expect(cuposInfo(capacidad: 30, inscritos: 24).nivel, NivelCupos.ok);

      final cinco = cuposInfo(capacidad: 30, inscritos: 25);
      expect(cinco.nivel, NivelCupos.ultimos);
      expect(cinco.texto, '¡Últimos 5 cupos!');

      final tres = cuposInfo(capacidad: 30, inscritos: 27);
      expect(tres.texto, '¡Últimos 3 cupos!');
      expect(tres.fraccion, closeTo(0.1, 1e-9));
    });

    test('un solo cupo usa singular', () {
      final uno = cuposInfo(capacidad: 30, inscritos: 29);
      expect(uno.texto, '¡Último cupo!');
      expect(uno.nivel, NivelCupos.ultimos);
    });

    test('sin cupos: Llena', () {
      final llena = cuposInfo(capacidad: 30, inscritos: 30);
      expect(llena.texto, 'Llena');
      expect(llena.nivel, NivelCupos.llena);
      expect(llena.llena, isTrue);
      expect(llena.fraccion, 0);
    });

    test('sobrecupo y capacidad 0 también cuentan como llena', () {
      expect(cuposInfo(capacidad: 30, inscritos: 35).llena, isTrue);
      expect(cuposInfo(capacidad: 30, inscritos: 35).disponibles, 0);
      expect(cuposInfo(capacidad: 0, inscritos: 0).llena, isTrue);
    });
  });

  group('acción del botón', () {
    AgendarAccion accion({
      bool cargando = false,
      bool suspendida = false,
      bool pasada = false,
      bool llena = false,
      bool agendada = false,
      bool bloqueada = false,
    }) => accionDeClase(
      cargando: cargando,
      suspendida: suspendida,
      pasada: pasada,
      llena: llena,
      agendada: agendada,
      bloqueada: bloqueada,
    );

    test('por defecto se puede reservar', () {
      expect(accion(), AgendarAccion.reservar);
      expect(accion().habilitada, isTrue);
      expect(accion().etiqueta, 'RESERVAR');
    });

    test('cada estado bloquea el botón y tiene su etiqueta', () {
      expect(accion(agendada: true), AgendarAccion.agendada);
      expect(accion(llena: true), AgendarAccion.llena);
      expect(accion(pasada: true), AgendarAccion.finalizada);
      expect(accion(pasada: true, suspendida: true), AgendarAccion.suspendida);
      expect(accion(cargando: true), AgendarAccion.cargando);

      for (final a in AgendarAccion.values) {
        expect(a.habilitada, a == AgendarAccion.reservar);
      }
      expect(AgendarAccion.agendada.etiqueta, 'AGENDADA');
      expect(AgendarAccion.llena.etiqueta, 'LLENA');
      expect(AgendarAccion.finalizada.etiqueta, 'FINALIZADA');
      expect(AgendarAccion.suspendida.etiqueta, 'SUSPENDIDA');
    });

    test('prioridad igual a la anterior: suspendida > finalizada > llena > '
        'agendada', () {
      expect(
        accion(suspendida: true, pasada: true, llena: true, agendada: true),
        AgendarAccion.suspendida,
      );
      expect(
        accion(pasada: true, llena: true, agendada: true),
        AgendarAccion.finalizada,
      );
      expect(accion(llena: true, agendada: true), AgendarAccion.llena);
      expect(accion(cargando: true, pasada: true), AgendarAccion.cargando);
    });

    test('bloqueada por público reemplaza a reservar', () {
      expect(accion(bloqueada: true), AgendarAccion.bloqueada);
      expect(accion(), AgendarAccion.reservar);
      expect(AgendarAccion.bloqueada.habilitada, isFalse);
      expect(AgendarAccion.bloqueada.etiqueta, 'NO DISPONIBLE');
    });

    test('suspendida, finalizada, llena y agendada mandan sobre bloqueada', () {
      expect(
        accion(bloqueada: true, suspendida: true),
        AgendarAccion.suspendida,
      );
      expect(accion(bloqueada: true, pasada: true), AgendarAccion.finalizada);
      expect(accion(bloqueada: true, llena: true), AgendarAccion.llena);
      expect(accion(bloqueada: true, agendada: true), AgendarAccion.agendada);
    });
  });

  group('plan', () {
    test('texto y fracción del plan limitado', () {
      expect(textoPlanLimitado(5, 8), '5 de 8 clases');
      expect(fraccionPlan(5, 8), closeTo(0.625, 1e-9));
      expect(fraccionPlan(9, 8), 1);
      expect(fraccionPlan(0, 8), 0);
    });

    test('un límite no positivo cuenta como agotado', () {
      expect(fraccionPlan(0, 0), 1);
    });
  });

  group('fechas', () {
    test('mes y año en mayúsculas', () {
      expect(mesAnioCorto(DateTime(2026, 12, 22)), 'DIC 2026');
      expect(mesAnioCorto(DateTime(2027, 1, 3)), 'ENE 2027');
      expect(mesAnioLargo(DateTime(2026, 12, 22)), 'DICIEMBRE 2026');
      expect(mesAnioLargo(DateTime(2027, 3, 1)), 'MARZO 2027');
    });

    test('lunes de la semana', () {
      expect(lunesDeSemana(DateTime(2026, 12, 22)), DateTime(2026, 12, 21));
      expect(lunesDeSemana(DateTime(2026, 12, 21)), DateTime(2026, 12, 21));
      expect(lunesDeSemana(DateTime(2026, 12, 27)), DateTime(2026, 12, 21));
      // Cruza de mes.
      expect(lunesDeSemana(DateTime(2027, 1, 2)), DateTime(2026, 12, 28));
    });

    test('rango agendable: hoy incluido, 90 días incluidos', () {
      final hoy = DateTime(2026, 12, 21);
      final fin = DateTime(2027, 3, 21);
      expect(enRangoAgendable(DateTime(2026, 12, 20), hoy, fin), isFalse);
      expect(enRangoAgendable(hoy, hoy, fin), isTrue);
      expect(
        enRangoAgendable(DateTime(2026, 12, 21, 23, 59), hoy, fin),
        isTrue,
      );
      expect(enRangoAgendable(fin, hoy, fin), isTrue);
      expect(enRangoAgendable(DateTime(2027, 3, 22), hoy, fin), isFalse);
    });

    test('acotarAlRango lleva el día al borde más cercano', () {
      final hoy = DateTime(2026, 12, 21);
      final fin = DateTime(2027, 3, 21);
      expect(acotarAlRango(DateTime(2026, 12, 1), hoy, fin), hoy);
      expect(acotarAlRango(DateTime(2027, 5, 1), hoy, fin), fin);
      expect(
        acotarAlRango(DateTime(2027, 1, 10, 15), hoy, fin),
        DateTime(2027, 1, 10),
      );
    });
  });

  group('semanaAdyacente', () {
    final hoy = DateTime(2026, 12, 23); // miércoles
    final fin = DateTime(2027, 3, 23);

    test('no se puede ir a una semana anterior a la de hoy', () {
      expect(
        semanaAdyacente(DateTime(2026, 12, 25), -1, hoy: hoy, ultimoDia: fin),
        isNull,
      );
    });

    test('semana siguiente conserva el día de la semana', () {
      expect(
        semanaAdyacente(DateTime(2026, 12, 24), 1, hoy: hoy, ultimoDia: fin),
        DateTime(2026, 12, 31),
      );
    });

    test('volver a la semana de hoy no cae en un día pasado', () {
      // Lunes 28 - 7 = lunes 21, anterior a hoy (miércoles 23): se acota.
      expect(
        semanaAdyacente(DateTime(2026, 12, 28), -1, hoy: hoy, ultimoDia: fin),
        hoy,
      );
      // Jueves 31 - 7 = jueves 24: sí es válido.
      expect(
        semanaAdyacente(DateTime(2026, 12, 31), -1, hoy: hoy, ultimoDia: fin),
        DateTime(2026, 12, 24),
      );
    });

    test('no pasa del último día agendable', () {
      // Último día: martes 23 mar 2027 (semana del lunes 22).
      expect(
        semanaAdyacente(DateTime(2027, 3, 22), 1, hoy: hoy, ultimoDia: fin),
        isNull,
      );
    });

    test('la última semana parcial se acota al último día', () {
      // Lunes 15 mar + 7 = lunes 22 (en rango). Jueves 18 + 7 = jueves 25,
      // fuera de rango pero su semana empieza el 22: se acota al 23.
      expect(
        semanaAdyacente(DateTime(2027, 3, 18), 1, hoy: hoy, ultimoDia: fin),
        fin,
      );
    });
  });

  group('clases por día', () {
    test('usa el horario del sábado en feriados de lunes a viernes', () {
      final soloSabado = [
        _clase('10:00', dias: const [6]),
      ];
      // Viernes 25 de diciembre (Navidad): usa el horario del sábado.
      expect(hayClasesEn(soloSabado, DateTime(2026, 12, 25)), isTrue);
      // Viernes 18 de diciembre (normal): no hay clases.
      expect(hayClasesEn(soloSabado, DateTime(2026, 12, 18)), isFalse);
      expect(hayClasesEn(soloSabado, DateTime(2026, 12, 19)), isTrue);
    });
  });

  group('días con reserva', () {
    test('cuenta agendadas, en espera de aprobación y asistidas', () {
      final dias = diasConReserva([
        _reserva(DateTime(2026, 12, 22), BookingStatus.confirmed),
        _reserva(DateTime(2026, 12, 23), BookingStatus.pendingApproval),
        _reserva(DateTime(2026, 12, 18), BookingStatus.attended),
      ]);
      expect(dias, {
        DateTime(2026, 12, 22),
        DateTime(2026, 12, 23),
        DateTime(2026, 12, 18),
      });
    });

    test('ignora canceladas, rechazadas y no asistidas', () {
      final dias = diasConReserva([
        _reserva(DateTime(2026, 12, 22), BookingStatus.cancelled),
        _reserva(DateTime(2026, 12, 23), BookingStatus.rejected),
        _reserva(DateTime(2026, 12, 24), BookingStatus.noShow),
      ]);
      expect(dias, isEmpty);
    });

    test(
      'dos reservas el mismo día cuentan una vez y se normaliza la hora',
      () {
        final dias = diasConReserva([
          _reserva(DateTime(2026, 12, 22, 7), BookingStatus.confirmed),
          _reserva(DateTime(2026, 12, 22, 19, 30), BookingStatus.confirmed),
        ]);
        expect(dias, {DateTime(2026, 12, 22)});
      },
    );
  });

  group('diasDeSemana', () {
    // Lun a jue y sábado. El viernes 25 es feriado (usa horario del sábado).
    final horarios = [
      _clase('07:00', dias: const [1, 2, 3, 4, 6]),
    ];
    final hoy = DateTime(2026, 12, 21); // lunes
    final fin = DateTime(2027, 3, 21);

    test('siete días de lunes a domingo con HOY y selección', () {
      final dias = diasDeSemana(
        seleccionado: DateTime(2026, 12, 22),
        hoy: hoy,
        ultimoDia: fin,
        horarios: horarios,
        diasReservados: {DateTime(2026, 12, 22)},
      );

      expect(dias.length, 7);
      expect(dias.map((d) => d.date.day), [21, 22, 23, 24, 25, 26, 27]);
      expect(dias.map((d) => d.label), [
        'HOY',
        'MAR',
        'MIÉ',
        'JUE',
        'VIE',
        'SÁB',
        'DOM',
      ]);
      expect(dias[0].today, isTrue);
      expect(dias[0].selected, isFalse);
      expect(dias[1].selected, isTrue);
      expect(dias.where((d) => d.selected).length, 1);
    });

    test(
      'puntos: gris con clases, ámbar si hay reserva, ninguno sin clases',
      () {
        final dias = diasDeSemana(
          seleccionado: DateTime(2026, 12, 22),
          hoy: hoy,
          ultimoDia: fin,
          horarios: horarios,
          diasReservados: {DateTime(2026, 12, 22)},
        );

        expect(dias[0].dots, [agendarPuntoClases]); // lunes
        expect(dias[1].dots, [agendarPuntoClases, agendarPuntoReserva]); // mar
        // Viernes 25 (Navidad): feriado, usa el horario del sábado.
        expect(dias[4].dots, [agendarPuntoClases]);
        expect(dias[4].disabled, isFalse);
        // Domingo: sin clases.
        expect(dias[6].dots, isEmpty);
        expect(dias[6].disabled, isTrue);
      },
    );

    test('días anteriores a hoy salen atenuados y sin punto gris', () {
      final dias = diasDeSemana(
        seleccionado: DateTime(2026, 12, 24),
        hoy: DateTime(2026, 12, 23),
        ultimoDia: fin,
        horarios: horarios,
      );
      expect(dias[0].date.day, 21);
      expect(dias[0].disabled, isTrue);
      expect(dias[0].dots, isEmpty);
      expect(dias[1].disabled, isTrue);
      expect(dias[2].today, isTrue);
      expect(dias[2].label, 'HOY');
      expect(dias[2].disabled, isFalse);
    });

    test('días después del último agendable salen atenuados', () {
      final dias = diasDeSemana(
        seleccionado: DateTime(2026, 12, 22),
        hoy: hoy,
        ultimoDia: DateTime(2026, 12, 23),
        horarios: horarios,
      );
      expect(dias[2].disabled, isFalse); // 23: último día
      expect(dias[3].disabled, isTrue); // 24: fuera
      expect(dias[3].dots, isEmpty);
    });

    test(
      'con los horarios aún sin cargar no se atenúa por falta de clases',
      () {
        final dias = diasDeSemana(
          seleccionado: DateTime(2026, 12, 22),
          hoy: hoy,
          ultimoDia: fin,
          horarios: null,
        );
        expect(dias.where((d) => d.disabled), isEmpty);
        expect(dias.expand((d) => d.dots), isEmpty);
      },
    );

    test('la reserva se marca aunque el día quede atenuado', () {
      final dias = diasDeSemana(
        seleccionado: DateTime(2026, 12, 22),
        hoy: hoy,
        ultimoDia: fin,
        horarios: horarios,
        diasReservados: {DateTime(2026, 12, 27)}, // domingo sin clases
      );
      expect(dias[6].disabled, isTrue);
      expect(dias[6].dots, [agendarPuntoReserva]);
    });
  });

  group('iniciales', () {
    test('dos o más palabras usan la primera letra de las dos primeras', () {
      expect(iniciales('Francisco Poveda'), 'FP');
      expect(iniciales('felipe román'), 'FR');
      expect(iniciales('  Ana   María  Pérez '), 'AM');
    });

    test('una palabra usa sus dos primeras letras', () {
      expect(iniciales('Felipe'), 'FE');
      expect(iniciales('X'), 'X');
    });

    test('vacío devuelve un marcador', () {
      expect(iniciales(''), '?');
      expect(iniciales('   '), '?');
    });
  });
}
