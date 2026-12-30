import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/services/chilean_holidays.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:ayutthaya_camp/features/familia/models/hijo.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/bookings/viewmodels/booking_viewmodel.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/pages/agendar_page.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/agendar_logic.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';
import 'package:ayutthaya_camp/features/schedules/viewmodels/class_schedule_viewmodel.dart';

import 'agendar_test_fonts.dart';

/// Fuente de datos que reenvía el último valor a quien se suscriba tarde: la
/// página solo escucha sus streams una vez cargada la localización.
class _Fuente<T> {
  final List<MultiStreamController<T>> _oyentes = [];
  T? _ultimo;
  Object? _error;
  bool _hayValor = false;

  late final Stream<T> stream = Stream<T>.multi((c) {
    _oyentes.add(c);
    if (_error != null) {
      c.addError(_error!);
    } else if (_hayValor) {
      c.add(_ultimo as T);
    }
    c.onCancel = () => _oyentes.remove(c);
  }, isBroadcast: true);

  void add(T valor) {
    _ultimo = valor;
    _hayValor = true;
    _error = null;
    for (final o in List.of(_oyentes)) {
      o.add(valor);
    }
  }

  void addError(Object error) {
    _error = error;
    for (final o in List.of(_oyentes)) {
      o.addError(error);
    }
  }
}

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'u1';

  @override
  String? get displayName => 'Ana Alumna';

  @override
  String? get email => 'ana@test.cl';
}

class _FakeAuthViewModel extends Fake implements AuthViewModel {
  /// Por defecto un hombre adulto: Muay Ying se le bloquea.
  PerfilAgendable perfil = const PerfilAgendable(sexo: SexoAlumno.hombre);

  @override
  User? get currentUser => _FakeUser();

  @override
  PerfilAgendable get perfilAgendable => perfil;

  @override
  String? get perfilActivoId => 'u1';

  @override
  String get perfilActivoNombre => 'Ana Alumna';

  @override
  String get perfilActivoEmail => 'ana@test.cl';

  @override
  bool get tieneHijos => false;

  @override
  Hijo? get hijoActivo => null;
}

class _FakeScheduleViewModel extends Fake implements ClassScheduleViewModel {
  final Stream<List<ClassSchedule>> stream;

  _FakeScheduleViewModel(this.stream);

  @override
  Stream<List<ClassSchedule>> getActiveSchedules() => stream;
}

/// Reemplaza a BookingViewModel sin tocar Firestore: cupos y reservas viven
/// en memoria.
class _FakeBookingViewModel extends Fake implements BookingViewModel {
  /// Reservas ya hechas por scheduleId.
  final Set<String> reservados;

  /// Inscritos por scheduleId (por defecto 0).
  final Map<String, int> inscritos;

  /// Clases que cuenta el servicio para el límite mensual.
  int reservadasEsteMes;

  final _Fuente<List<Booking>> reservas = _Fuente<List<Booking>>();

  final List<Booking> creadas = [];
  bool crearOk = true;

  _FakeBookingViewModel({
    Set<String>? reservados,
    Map<String, int>? inscritos,
    this.reservadasEsteMes = 0,
  }) : reservados = reservados ?? {},
       inscritos = inscritos ?? {};

  @override
  String? get errorMessage => 'Error simulado';

  @override
  Future<int> getBookedCount(String scheduleId, DateTime classDate) async =>
      inscritos[scheduleId] ?? 0;

  @override
  Future<bool> hasUserBookedSchedule(
    String userId,
    String scheduleId,
    DateTime classDate,
  ) async => reservados.contains(scheduleId);

  @override
  Future<bool> hasBookingForClass(
    String userId,
    String scheduleId,
    DateTime classDate,
  ) async => reservados.contains(scheduleId);

  @override
  Stream<List<Booking>> getUserBookings(String userId) => reservas.stream;

  @override
  Future<int> getUserBookedClassesThisMonth(
    String userId,
    DateTime referenceDate,
  ) async => reservadasEsteMes;

  @override
  Future<bool> createBooking(Booking booking) async {
    creadas.add(booking);
    if (crearOk) {
      reservados.add(booking.scheduleId);
      inscritos[booking.scheduleId] = (inscritos[booking.scheduleId] ?? 0) + 1;
    }
    return crearOk;
  }
}

ClassSchedule _clase(
  String time, {
  String instructor = 'Francisco Poveda',
  String type = 'Muay Thai',
  int capacity = 30,
  List<int> dias = const [1, 2, 3, 4, 5, 6, 7],
  PublicoClase publico = PublicoClase.todos,
}) => ClassSchedule(
  id: 'c$time',
  time: time,
  instructor: instructor,
  type: type,
  capacity: capacity,
  daysOfWeek: dias,
  publico: publico,
  createdAt: DateTime(2026, 1, 1),
);

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

class _Escenario {
  final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();
  final _FakeBookingViewModel bookings;
  final _Fuente<List<ClassSchedule>> horarios = _Fuente<List<ClassSchedule>>();
  final _Fuente<Set<String>> suspendidos = _Fuente<Set<String>>();

  _Escenario({_FakeBookingViewModel? bookings})
    : bookings = bookings ?? _FakeBookingViewModel();

  Widget app() => MultiProvider(
    providers: [
      Provider<AuthViewModel>.value(value: _FakeAuthViewModel()),
      Provider<BookingViewModel>.value(value: bookings),
      Provider<ClassScheduleViewModel>.value(
        value: _FakeScheduleViewModel(horarios.stream),
      ),
    ],
    child: MaterialApp(
      home: AgendarPage(
        firestore: firestore,
        suspendedIdsForDate: (_) => suspendidos.stream,
      ),
    ),
  );
}

Future<_Escenario> _abrir(
  WidgetTester tester,
  List<ClassSchedule> horarios, {
  _FakeBookingViewModel? bookings,
  Map<String, dynamic>? usuario,
  Set<String> suspendidos = const {},
}) async {
  final e = _Escenario(bookings: bookings);
  await e.firestore.collection('users').doc('u1').set(usuario ?? {});
  e.horarios.add(horarios);
  e.suspendidos.add(suspendidos);

  await tester.pumpWidget(e.app());
  await tester.pumpAndSettle();
  return e;
}

/// Pasa a la semana siguiente deslizando la tira. A partir de ahí el día
/// elegido nunca es hoy, así que ninguna clase figura como finalizada y los
/// tests no dependen de la hora a la que se ejecutan.
Future<DateTime> _irASemanaSiguiente(WidgetTester tester) async {
  await tester.fling(find.byType(DashDayStrip), const Offset(-250, 0), 900);
  await tester.pumpAndSettle();
  final hoy = soloFecha(DateTime.now());
  return DateTime(hoy.year, hoy.month, hoy.day + 7);
}

void main() {
  final hoy = soloFecha(DateTime.now());

  setUpAll(() async {
    // Los view models falsos no son ChangeNotifier reales: se inyectan con
    // Provider.value y se desactiva el chequeo de tipos "Listenable".
    Provider.debugCheckInvalidValueType = null;
    await cargarFuentesReales();
  });

  group('encabezado y fecha', () {
    testWidgets('título, botón del mes y fecha larga del día', (tester) async {
      _telefono(tester);
      await _abrir(tester, [_clase('23:59')]);

      expect(find.text('AGENDAR CLASE'), findsOneWidget);
      expect(find.text(mesAnioCorto(hoy)), findsOneWidget);
      expect(find.text(dashFechaLarga(hoy).toUpperCase()), findsOneWidget);
      expect(find.text('HOY'), findsOneWidget);
      // Ya no existen el banner ni los chips del diseño anterior.
      expect(find.text('Clases Disponibles'), findsNothing);
      expect(find.text('Todos los niveles'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mientras cargan los horarios hay spinner', (tester) async {
      _telefono(tester);
      final e = _Escenario();
      await e.firestore.collection('users').doc('u1').set({});
      await tester.pumpWidget(e.app());
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(find.text('RESERVAR'), findsNothing);
    });
  });

  group('lista de clases', () {
    testWidgets('agrupa por franja y muestra 60 MIN solo en la primera', (
      tester,
    ) async {
      _telefono(tester, alto: 1400);
      await _abrir(tester, [
        _clase('19:30'),
        _clase('07:00'),
        _clase('18:00'),
        _clase('12:30'),
      ]);

      expect(find.text('MAÑANA'), findsOneWidget);
      expect(find.text('TARDE'), findsOneWidget);
      expect(find.text('NOCHE'), findsOneWidget);

      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('12:30'), findsOneWidget);
      expect(find.text('18:00'), findsOneWidget);
      expect(find.text('19:30'), findsOneWidget);

      // Primera clase del día: 60 min. Las demás: 90 min.
      expect(find.text('60 MIN'), findsOneWidget);
      expect(find.text('90 MIN'), findsNWidgets(3));

      // Orden vertical: mañana, tarde, noche.
      double y(String t) => tester.getTopLeft(find.text(t)).dy;
      expect(y('MAÑANA') < y('TARDE'), isTrue);
      expect(y('TARDE') < y('NOCHE'), isTrue);
      expect(y('07:00') < y('12:30'), isTrue);
      expect(y('18:00') < y('19:30'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin clases de mañana no hay grupo Mañana', (tester) async {
      _telefono(tester);
      await _abrir(tester, [_clase('20:00')]);

      expect(find.text('MAÑANA'), findsNothing);
      expect(find.text('TARDE'), findsNothing);
      expect(find.text('NOCHE'), findsOneWidget);
      // Única clase del día: es la primera, dura 60.
      expect(find.text('60 MIN'), findsOneWidget);
    });

    testWidgets('una clase de hoy que ya pasó figura como FINALIZADA', (
      tester,
    ) async {
      _telefono(tester);
      // 00:00 siempre es una hora ya pasada hoy.
      await _abrir(tester, [_clase('00:00')]);

      expect(find.text('FINALIZADA'), findsOneWidget);
      expect(find.text('RESERVAR'), findsNothing);
    });

    testWidgets('estados del botón según la clase', (tester) async {
      _telefono(tester, alto: 1400);
      final bookings = _FakeBookingViewModel(
        reservados: {'c23:00'},
        inscritos: {'c22:00': 30, 'c23:30': 27},
      );
      await _abrir(
        tester,
        [_clase('21:00'), _clase('22:00'), _clase('23:00'), _clase('23:30')],
        bookings: bookings,
        suspendidos: {'c21:00'},
      );
      await _irASemanaSiguiente(tester);

      expect(find.text('SUSPENDIDA'), findsOneWidget);
      expect(find.text('LLENA'), findsOneWidget);
      expect(find.text('AGENDADA'), findsOneWidget);
      expect(find.text('RESERVAR'), findsOneWidget);
      expect(find.text('FINALIZADA'), findsNothing);

      expect(find.text('Llena'), findsOneWidget);
      expect(find.text('¡Últimos 3 cupos!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un hombre ve Muay Ying bloqueada con el motivo', (
      tester,
    ) async {
      _telefono(tester, alto: 1400);
      await _abrir(tester, [
        _clase('21:00'),
        _clase(
          '22:00',
          type: 'Muay Ying',
          instructor: 'Dante',
          publico: PublicoClase.mujeres,
        ),
        _clase('23:00', type: 'Muay Thai Kids', publico: PublicoClase.ninos),
      ]);
      await _irASemanaSiguiente(tester);

      expect(find.text('RESERVAR'), findsOneWidget); // la de las 21:00
      expect(find.text('NO DISPONIBLE'), findsNWidgets(2));
      expect(find.text('Solo para peleadoras'), findsOneWidget);
      expect(find.text('Solo para niños'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('día sin clases: estado vacío', (tester) async {
      _telefono(tester);
      final efectivo = ChileanHolidays.effectiveDayOfWeek(hoy);
      final otros = [
        for (var d = 1; d <= 7; d++)
          if (d != efectivo) d,
      ];
      await _abrir(tester, [_clase('23:59', dias: otros)]);

      expect(
        find.text('No hay clases disponibles\npara este día'),
        findsOneWidget,
      );
      expect(find.text('RESERVAR'), findsNothing);
      expect(find.text('NOCHE'), findsNothing);
    });

    testWidgets('error al cargar: mensaje y pista del índice', (tester) async {
      _telefono(tester);
      final e = _Escenario();
      await e.firestore.collection('users').doc('u1').set({});
      e.horarios.addError('The query requires an index');
      await tester.pumpWidget(e.app());
      await tester.pumpAndSettle();

      expect(find.text('Error al cargar clases'), findsOneWidget);
      expect(find.text('The query requires an index'), findsOneWidget);
      expect(find.textContaining('Necesitas crear un índice'), findsOneWidget);
      // La tira sigue visible.
      expect(find.text('HOY'), findsOneWidget);
    });
  });

  group('plan del alumno', () {
    testWidgets('plan ilimitado: chip verde', (tester) async {
      _telefono(tester);
      await _abrir(tester, [_clase('23:59')]);
      expect(find.text('Plan ilimitado'), findsOneWidget);
    });

    testWidgets('plan limitado: X de Y clases', (tester) async {
      _telefono(tester);
      await _abrir(
        tester,
        [_clase('23:59')],
        usuario: {'classesPerMonth': 8},
        bookings: _FakeBookingViewModel(reservadasEsteMes: 5),
      );
      expect(find.text('5 de 8 clases'), findsOneWidget);
      expect(find.text('Plan ilimitado'), findsNothing);
    });
  });

  group('reserva', () {
    testWidgets('confirmar crea la reserva y la tarjeta pasa a AGENDADA', (
      tester,
    ) async {
      _telefono(tester);
      final bookings = _FakeBookingViewModel(reservadasEsteMes: 2);
      await _abrir(
        tester,
        [_clase('23:59')],
        usuario: {'classesPerMonth': 8},
        bookings: bookings,
      );
      final dia = await _irASemanaSiguiente(tester);
      expect(find.text('2 de 8 clases'), findsOneWidget);

      await tester.tap(find.text('RESERVAR'));
      await tester.pumpAndSettle();
      expect(find.text('Confirmar Reserva'), findsOneWidget);

      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();

      expect(bookings.creadas, hasLength(1));
      final reserva = bookings.creadas.single;
      expect(reserva.userId, 'u1');
      expect(reserva.scheduleId, 'c23:59');
      expect(reserva.scheduleTime, '23:59');
      expect(reserva.classDate, dia);
      expect(
        find.text('Clase "Muay Thai" reservada exitosamente'),
        findsOneWidget,
      );

      // La tarjeta se recarga: ahora figura como agendada.
      expect(find.text('AGENDADA'), findsOneWidget);
      expect(find.text('RESERVAR'), findsNothing);
    });

    testWidgets('cancelar el diálogo no reserva', (tester) async {
      _telefono(tester);
      final bookings = _FakeBookingViewModel();
      await _abrir(tester, [_clase('23:59')], bookings: bookings);
      await _irASemanaSiguiente(tester);

      await tester.tap(find.text('RESERVAR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(bookings.creadas, isEmpty);
      expect(find.text('RESERVAR'), findsOneWidget);
    });

    testWidgets('si falla la reserva muestra el error y no cambia el botón', (
      tester,
    ) async {
      _telefono(tester);
      final bookings = _FakeBookingViewModel()..crearOk = false;
      await _abrir(tester, [_clase('23:59')], bookings: bookings);
      await _irASemanaSiguiente(tester);

      await tester.tap(find.text('RESERVAR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();

      expect(find.text('Error simulado'), findsOneWidget);
      expect(find.text('RESERVAR'), findsOneWidget);
    });

    testWidgets('si ya tiene reserva avisa y no abre el diálogo', (
      tester,
    ) async {
      _telefono(tester);
      // La tarjeta cree que no está agendada (carga vieja), pero al tocar la
      // verificación en vivo detecta la reserva.
      final bookings = _FakeBookingViewModel();
      await _abrir(tester, [_clase('23:59')], bookings: bookings);
      await _irASemanaSiguiente(tester);

      bookings.reservados.add('c23:59');
      await tester.tap(find.text('RESERVAR'));
      await tester.pumpAndSettle();

      expect(
        find.text('Ya tienes una reserva para esta clase'),
        findsOneWidget,
      );
      expect(find.text('Confirmar Reserva'), findsNothing);
      expect(bookings.creadas, isEmpty);
    });
  });

  group('tira de días y mes', () {
    testWidgets('deslizar la tira cambia de semana', (tester) async {
      _telefono(tester);
      await _abrir(tester, [_clase('23:59')]);

      final proxima = await _irASemanaSiguiente(tester);
      expect(find.text(dashFechaLarga(proxima).toUpperCase()), findsOneWidget);
      expect(find.text(mesAnioCorto(proxima)), findsOneWidget);

      // De vuelta a la semana de hoy.
      await tester.fling(find.byType(DashDayStrip), const Offset(250, 0), 900);
      await tester.pumpAndSettle();
      expect(find.text(dashFechaLarga(hoy).toUpperCase()), findsOneWidget);
    });

    testWidgets('no se puede ir a una semana anterior a la de hoy', (
      tester,
    ) async {
      _telefono(tester);
      await _abrir(tester, [_clase('23:59')]);

      await tester.fling(find.byType(DashDayStrip), const Offset(250, 0), 900);
      await tester.pumpAndSettle();
      expect(find.text(dashFechaLarga(hoy).toUpperCase()), findsOneWidget);
    });

    testWidgets('el botón del mes abre el calendario y IR A HOY lo cierra', (
      tester,
    ) async {
      _telefono(tester);
      await _abrir(tester, [_clase('23:59')]);

      // Primero se va a otra semana para comprobar que IR A HOY vuelve.
      final proxima = await _irASemanaSiguiente(tester);
      expect(find.text(dashFechaLarga(proxima).toUpperCase()), findsOneWidget);

      await tester.tap(find.text(mesAnioCorto(proxima)));
      await tester.pumpAndSettle();

      expect(find.text(mesAnioLargo(proxima)), findsOneWidget);
      expect(find.text('Hay clases'), findsOneWidget);
      expect(find.text('Tienes clase'), findsOneWidget);

      await tester.tap(find.text('IR A HOY'));
      await tester.pumpAndSettle();

      expect(find.text('IR A HOY'), findsNothing);
      expect(find.text(dashFechaLarga(hoy).toUpperCase()), findsOneWidget);
    });

    testWidgets('tocar fuera del calendario lo cierra sin cambiar el día', (
      tester,
    ) async {
      _telefono(tester);
      await _abrir(tester, [_clase('23:59')]);

      await tester.tap(find.text(mesAnioCorto(hoy)));
      await tester.pumpAndSettle();
      expect(find.text('IR A HOY'), findsOneWidget);

      // El scrim cubre el fondo: se toca abajo, lejos del panel.
      await tester.tapAt(const Offset(187, 780));
      await tester.pumpAndSettle();

      expect(find.text('IR A HOY'), findsNothing);
      expect(find.text(dashFechaLarga(hoy).toUpperCase()), findsOneWidget);
    });

    testWidgets('las reservas del alumno marcan su día con punto ámbar', (
      tester,
    ) async {
      _telefono(tester);
      final bookings = _FakeBookingViewModel();
      await _abrir(tester, [_clase('23:59')], bookings: bookings);

      DashDay diaDeHoy() => tester
          .widget<DashDayStrip>(find.byType(DashDayStrip))
          .days
          .firstWhere((d) => d.today);

      expect(diaDeHoy().dots, isNot(contains(agendarPuntoReserva)));

      bookings.reservas.add([
        Booking(
          userId: 'u1',
          userName: 'Ana',
          userEmail: 'a@a.cl',
          scheduleId: 'c23:59',
          scheduleTime: '23:59',
          scheduleType: 'Muay Thai',
          instructor: 'Francisco Poveda',
          classDate: hoy,
          createdAt: DateTime.now(),
        ),
      ]);
      await tester.pumpAndSettle();

      expect(diaDeHoy().dots, contains(agendarPuntoReserva));
      // Hay clases hoy: también el punto gris.
      expect(diaDeHoy().dots, contains(agendarPuntoClases));
    });

    testWidgets('un día sin clases queda atenuado en la tira', (tester) async {
      _telefono(tester);
      final efectivo = ChileanHolidays.effectiveDayOfWeek(hoy);
      await _abrir(tester, [
        _clase(
          '23:59',
          dias: [
            for (var d = 1; d <= 7; d++)
              if (d != efectivo) d,
          ],
        ),
      ]);

      final dia = tester
          .widget<DashDayStrip>(find.byType(DashDayStrip))
          .days
          .firstWhere((d) => d.today);
      expect(dia.disabled, isTrue);
      expect(dia.dots, isEmpty);
    });
  });

  group('diseño angosto', () {
    for (final ancho in [320.0, 375.0]) {
      testWidgets('sin overflow a $ancho pt con todas las franjas', (
        tester,
      ) async {
        _telefono(tester, ancho: ancho, alto: 700);
        await _abrir(
          tester,
          [
            _clase('07:00', instructor: 'Francisco Alejandro Poveda'),
            _clase('12:30'),
            _clase('18:00', capacity: 5),
            _clase('19:30'),
          ],
          usuario: {'classesPerMonth': 8},
          bookings: _FakeBookingViewModel(
            reservadasEsteMes: 7,
            inscritos: {'c18:00': 3},
            reservados: {'c19:30'},
          ),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
