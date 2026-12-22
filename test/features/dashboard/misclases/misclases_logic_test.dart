import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/misclases_logic.dart';

// Lunes 21 de diciembre de 2026, 12:00.
final _now = DateTime(2026, 12, 21, 12, 0);

Booking _reserva({
  required DateTime dia,
  String hora = '19:00',
  BookingStatus status = BookingStatus.confirmed,
  bool confirmada = false,
  String id = 'b',
}) => Booking(
  id: id,
  userId: 'u1',
  userName: 'Ana',
  userEmail: 'ana@test.cl',
  scheduleId: 's$hora',
  scheduleTime: hora,
  scheduleType: 'Muay Thai',
  instructor: 'Felipe Román',
  classDate: DateTime(dia.year, dia.month, dia.day),
  status: status,
  createdAt: DateTime(2026, 12, 1),
  userConfirmedAttendance: confirmada,
);

final _hoy = DateTime(2026, 12, 21);
final _ayer = DateTime(2026, 12, 20);
final _manana = DateTime(2026, 12, 22);

void main() {
  group('qué reservas va en cada pestaña', () {
    bool en(Booking b, MisClasesTab t) => perteneceATab(b, t, _now);

    test('agendadas de hoy y futuras van en Próximas; las pasadas no', () {
      expect(en(_reserva(dia: _hoy), MisClasesTab.proximas), isTrue);
      expect(en(_reserva(dia: _manana), MisClasesTab.proximas), isTrue);
      expect(en(_reserva(dia: _ayer), MisClasesTab.proximas), isFalse);
      expect(en(_reserva(dia: _ayer), MisClasesTab.completadas), isFalse);
    });

    test('por aprobar: de hoy en Próximas, de otro día en Completadas', () {
      final hoy = _reserva(dia: _hoy, status: BookingStatus.pendingApproval);
      final ayer = _reserva(dia: _ayer, status: BookingStatus.pendingApproval);
      expect(en(hoy, MisClasesTab.proximas), isTrue);
      expect(en(hoy, MisClasesTab.completadas), isFalse);
      expect(en(ayer, MisClasesTab.proximas), isFalse);
      expect(en(ayer, MisClasesTab.completadas), isTrue);
    });

    test('asistió, no asistió y rechazada van en Completadas', () {
      for (final s in [
        BookingStatus.attended,
        BookingStatus.noShow,
        BookingStatus.rejected,
      ]) {
        final b = _reserva(dia: _ayer, status: s);
        expect(en(b, MisClasesTab.completadas), isTrue, reason: '$s');
        expect(en(b, MisClasesTab.proximas), isFalse, reason: '$s');
        expect(en(b, MisClasesTab.canceladas), isFalse, reason: '$s');
      }
    });

    test('las canceladas solo van en Canceladas, sea cual sea el día', () {
      for (final d in [_ayer, _hoy, _manana]) {
        final b = _reserva(dia: d, status: BookingStatus.cancelled);
        expect(en(b, MisClasesTab.canceladas), isTrue);
        expect(en(b, MisClasesTab.proximas), isFalse);
        expect(en(b, MisClasesTab.completadas), isFalse);
      }
    });

    test('reservasDeTab ordena por día y hora', () {
      final lista = [
        _reserva(dia: _manana, hora: '07:00', id: 'c'),
        _reserva(dia: _hoy, hora: '20:30', id: 'b'),
        _reserva(dia: _hoy, hora: '07:00', id: 'a'),
        _reserva(dia: _ayer, status: BookingStatus.attended, id: 'x'),
      ];
      final ids = reservasDeTab(
        lista,
        MisClasesTab.proximas,
        _now,
      ).map((b) => b.id);
      expect(ids, ['a', 'b', 'c']);
    });

    test('el historial va de la más reciente a la más antigua', () {
      final lista = [
        for (final status in [BookingStatus.attended, BookingStatus.cancelled])
          for (final (dia, hora) in [
            (_ayer, '07:00'),
            (_ayer, '20:30'),
            (_hoy, '07:00'),
          ])
            _reserva(
              dia: dia,
              hora: hora,
              status: status,
              id: '${dia.day} $hora',
            ),
      ];
      for (final tab in [MisClasesTab.completadas, MisClasesTab.canceladas]) {
        expect(reservasDeTab(lista, tab, _now).map((b) => b.id), [
          '${_hoy.day} 07:00',
          '${_ayer.day} 20:30',
          '${_ayer.day} 07:00',
        ]);
      }
    });

    test('subtituloProximas distingue singular y plural', () {
      expect(subtituloProximas(2), '2 próximas');
      expect(subtituloProximas(1), '1 próxima');
      expect(subtituloProximas(0), '0 próximas');
    });
  });

  group('agrupar por día', () {
    test('etiquetas Hoy, Mañana y fecha larga', () {
      expect(etiquetaGrupo(_hoy, _now), 'Hoy');
      expect(etiquetaGrupo(_manana, _now), 'Mañana');
      // Mismo mes: basta el día (el bloque de fecha ya muestra el mes).
      expect(etiquetaGrupo(DateTime(2026, 12, 24), _now), 'Jueves 24');
      // Otro mes del mismo año: se agrega el mes.
      expect(
        etiquetaGrupo(DateTime(2026, 9, 3), _now),
        'Jueves 3 de septiembre',
      );
      // Año distinto al actual: se agrega.
      expect(
        etiquetaGrupo(DateTime(2025, 9, 3), _now),
        'Miércoles 3 de septiembre 2025',
      );
    });

    test('junta las reservas de un mismo día y conserva el orden', () {
      final grupos = agruparPorDia([
        _reserva(dia: _hoy, hora: '07:00', id: 'a'),
        _reserva(dia: _hoy, hora: '19:00', id: 'b'),
        _reserva(dia: _manana, hora: '07:00', id: 'c'),
        _reserva(dia: DateTime(2026, 12, 24), id: 'd'),
      ], _now);

      expect(grupos.map((g) => g.etiqueta), ['Hoy', 'Mañana', 'Jueves 24']);
      expect(grupos[0].reservas.map((b) => b.id), ['a', 'b']);
      expect(grupos[1].reservas.map((b) => b.id), ['c']);
    });

    test('sin reservas no hay grupos', () {
      expect(agruparPorDia(const [], _now), isEmpty);
    });
  });

  test('bloque de fecha: día de la semana y mes en mayúsculas', () {
    expect(diaSemanaCorto(DateTime(2026, 12, 21)), 'LUN');
    expect(diaSemanaCorto(DateTime(2026, 12, 24)), 'JUE');
    expect(diaSemanaCorto(DateTime(2026, 12, 27)), 'DOM');
    expect(mesCortoMayus(DateTime(2026, 12, 21)), 'DIC');
    expect(mesCortoMayus(DateTime(2026, 9, 1)), 'SEP');
    expect(mesCortoMayus(DateTime(2026, 3, 1)), 'MAR');
    expect(mesCortoMayus(DateTime(2026, 8, 1)), 'AGO');
  });

  group('estado único de la reserva', () {
    EstadoReserva estado(Booking b, {List<String> horarios = const []}) =>
        estadoDeReserva(b, now: _now, horariosDia: horarios);

    test('uno por cada estado de la reserva', () {
      expect(estado(_reserva(dia: _manana)), EstadoReserva.agendada);
      expect(
        estado(_reserva(dia: _ayer, status: BookingStatus.attended)),
        EstadoReserva.asistio,
      );
      expect(
        estado(_reserva(dia: _ayer, status: BookingStatus.noShow)),
        EstadoReserva.noAsistio,
      );
      expect(
        estado(_reserva(dia: _manana, status: BookingStatus.cancelled)),
        EstadoReserva.cancelada,
      );
      expect(
        estado(_reserva(dia: _hoy, status: BookingStatus.pendingApproval)),
        EstadoReserva.porAprobar,
      );
      expect(
        estado(_reserva(dia: _ayer, status: BookingStatus.rejected)),
        EstadoReserva.rechazada,
      );
    });

    test('agendada ya confirmada por el alumno: Confirmada', () {
      expect(
        estado(_reserva(dia: _hoy, confirmada: true)),
        EstadoReserva.confirmada,
      );
    });

    test('agendada con la ventana cerrada y sin confirmar: No confirmada', () {
      // 07:00 + 90 min + 15 min de gracia = 08:45 < 12:00.
      expect(
        estado(_reserva(dia: _hoy, hora: '07:00')),
        EstadoReserva.noConfirmada,
      );
      // Primera clase del día (60 min): 06:00 + 60 + 15 = 07:15, ya cerró.
      expect(
        estado(
          _reserva(dia: _hoy, hora: '06:00'),
          horarios: ['06:00', '19:00'],
        ),
        EstadoReserva.noConfirmada,
      );
      // Clase de la tarde: aún no.
      expect(
        estado(_reserva(dia: _hoy, hora: '19:00')),
        EstadoReserva.agendada,
      );
    });

    test('un solo texto por estado', () {
      expect(
        EstadoReserva.values.map(textoEstado).toSet().length,
        EstadoReserva.values.length,
      );
      expect(textoEstado(EstadoReserva.agendada), 'Agendada');
      expect(textoEstado(EstadoReserva.asistio), 'Asistió');
      expect(textoEstado(EstadoReserva.noAsistio), 'No asistió');
      expect(textoEstado(EstadoReserva.cancelada), 'Cancelada');
      expect(textoEstado(EstadoReserva.porAprobar), 'Por aprobar');
      expect(textoEstado(EstadoReserva.rechazada), 'Rechazada');
    });
  });

  group('acciones', () {
    AccionesReserva acciones(
      Booking b, {
      DateTime? now,
      List<String> horarios = const [],
    }) => accionesDeReserva(b, now: now ?? _now, horariosDia: horarios);

    test(
      'clase de hoy antes de la ventana: confirmar bloqueado con la hora',
      () {
        final a = acciones(
          _reserva(dia: _hoy, hora: '19:00'),
          now: DateTime(2026, 12, 21, 18, 0),
        );
        expect(a.confirmar, AccionConfirmar.bloqueada);
        expect(a.disponibleDesde, '18:45');
        expect(
          textoDisponibleDesde(a.disponibleDesde!),
          'Disponible desde las 18:45',
        );
        // Hoy no se puede cancelar: solo se avisa.
        expect(a.cancelar, AccionCancelar.noDisponible);
      },
    );

    test('la hora de apertura se rellena con ceros', () {
      final a = acciones(
        _reserva(dia: _hoy, hora: '07:00'),
        now: DateTime(2026, 12, 21, 5, 0),
      );
      expect(a.disponibleDesde, '06:45');
    });

    test('dentro de la ventana: confirmar habilitado (15 min antes)', () {
      final a = acciones(
        _reserva(dia: _hoy, hora: '19:00'),
        now: DateTime(2026, 12, 21, 18, 45),
      );
      expect(a.confirmar, AccionConfirmar.habilitada);
      expect(a.disponibleDesde, isNull);
    });

    test('ventana cerrada: sin acciones', () {
      // 19:00 + 90 + 20 = 20:50.
      final a = acciones(
        _reserva(dia: _hoy, hora: '19:00'),
        now: DateTime(2026, 12, 21, 20, 50),
      );
      expect(a.confirmar, AccionConfirmar.oculta);
      expect(a.cancelar, AccionCancelar.oculta);
    });

    test('la primera clase del día cierra 30 min antes que las demás', () {
      final now = DateTime(2026, 12, 21, 20, 20);
      final primera = acciones(
        _reserva(dia: _hoy, hora: '19:00'),
        now: now,
        horarios: ['19:00', '20:30'],
      );
      final otra = acciones(
        _reserva(dia: _hoy, hora: '19:00'),
        now: now,
        horarios: ['07:00', '19:00'],
      );
      expect(primera.confirmar, AccionConfirmar.oculta);
      expect(otra.confirmar, AccionConfirmar.habilitada);
    });

    test('ya confirmada por el alumno: sin botón de confirmar ni nota', () {
      final a = acciones(
        _reserva(dia: _hoy, hora: '19:00', confirmada: true),
        now: DateTime(2026, 12, 21, 18, 50),
      );
      expect(a.confirmar, AccionConfirmar.oculta);
      expect(a.cancelar, AccionCancelar.oculta);
    });

    test('cancelar: con 24 h o más está habilitada', () {
      // Mañana 12:00 con now 12:00 son exactamente 24 h.
      final a = acciones(_reserva(dia: _manana, hora: '12:00'));
      expect(a.horasParaClase, 24);
      expect(a.cancelar, AccionCancelar.habilitada);
      expect(a.confirmar, AccionConfirmar.oculta);
    });

    test('cancelar: con menos de 24 h queda no disponible', () {
      final a = acciones(
        _reserva(dia: _manana, hora: '12:00'),
        now: DateTime(2026, 12, 21, 12, 0, 1),
      );
      expect(a.horasParaClase, 23);
      expect(a.cancelar, AccionCancelar.noDisponible);
    });

    test('solo las reservas agendadas tienen acciones', () {
      for (final s in [
        BookingStatus.attended,
        BookingStatus.noShow,
        BookingStatus.cancelled,
        BookingStatus.pendingApproval,
        BookingStatus.rejected,
      ]) {
        final a = acciones(_reserva(dia: _manana, status: s));
        expect(a.confirmar, AccionConfirmar.oculta, reason: '$s');
        expect(a.cancelar, AccionCancelar.oculta, reason: '$s');
      }
    });
  });

  group('textos', () {
    test('hora en formato 12 h para los mensajes', () {
      expect(hora12('00:30'), '12:30 AM');
      expect(hora12('07:00'), '7:00 AM');
      expect(hora12('12:00'), '12:00 PM');
      expect(hora12('19:30'), '7:30 PM');
    });

    test('mensaje de cancelación bloqueada', () {
      expect(
        mensajeCancelacionBloqueada(
          fecha: '22 dic 2026',
          hora: '7:00 AM',
          horas: 5,
        ),
        'Para cancelar una clase debes hacerlo con al menos 24 horas de anticipación.\n\n'
        'Tu clase es el 22 dic 2026 a las 7:00 AM.\n\n'
        'Faltan 5 horas para tu clase.',
      );
    });

    test('mensaje de confirmación de cancelación', () {
      expect(
        mensajeConfirmarCancelacion(
          tipo: 'Muay Thai',
          fecha: '24 dic 2026',
          hora: '7:00 PM',
          horas: 70,
        ),
        '¿Estás seguro de cancelar tu clase de Muay Thai del 24 dic 2026 a las 7:00 PM?\n\n'
        'Faltan 70 horas para tu clase.',
      );
    });

    test('mensajes vacíos por pestaña', () {
      expect(mensajeVacio(MisClasesTab.proximas), 'No tienes clases próximas');
      expect(
        mensajeVacio(MisClasesTab.canceladas),
        'No tienes clases canceladas',
      );
      expect(
        mensajeVacio(MisClasesTab.completadas),
        'Aún no has completado ninguna clase',
      );
    });

    test('detecta el error de índice de Firestore', () {
      expect(esErrorDeIndice('The query requires an index'), isTrue);
      expect(esErrorDeIndice(Exception('permission-denied')), isFalse);
      expect(esErrorDeIndice(null), isFalse);
    });
  });
}
