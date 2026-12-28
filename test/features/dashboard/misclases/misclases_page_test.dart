import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/bookings/viewmodels/booking_viewmodel.dart';
import 'package:ayutthaya_camp/features/class_photos/models/class_photo.dart';
import 'package:ayutthaya_camp/features/class_photos/presentation/class_photo_widgets.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/pages/mis_clases_page.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/misclases_widgets.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';
import 'package:ayutthaya_camp/features/schedules/viewmodels/class_schedule_viewmodel.dart';

import 'misclases_test_fonts.dart';

/// Fuente de datos que reenvía el último valor a quien se suscriba tarde: la
/// página solo escucha sus streams una vez cargada la localización.
class _Fuente<T> {
  final List<MultiStreamController<T>> _oyentes = [];
  T? _ultimo;
  Object? _error;
  bool _hayValor = false;
  int suscripciones = 0;

  late final Stream<T> stream = Stream<T>.multi((c) {
    suscripciones++;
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
}

class _FakeAuthViewModel extends Fake implements AuthViewModel {
  final bool conUsuario;

  _FakeAuthViewModel({this.conUsuario = true});

  @override
  User? get currentUser => conUsuario ? _FakeUser() : null;

  @override
  String? get perfilActivoId => conUsuario ? 'u1' : null;
}

class _FakeScheduleViewModel extends Fake implements ClassScheduleViewModel {
  final List<ClassSchedule> horarios;

  _FakeScheduleViewModel(this.horarios);

  @override
  Stream<List<ClassSchedule>> getActiveSchedules() => Stream.value(horarios);
}

class _FakeBookingViewModel extends Fake implements BookingViewModel {
  final _Fuente<List<Booking>> reservas = _Fuente<List<Booking>>();
  final List<String> confirmadas = [];
  final List<(String, String)> canceladas = [];
  bool confirmarOk = true;
  bool cancelarOk = true;

  @override
  String? get errorMessage => 'Error simulado';

  @override
  Stream<List<Booking>> getUserBookings(String userId) => reservas.stream;

  final _Fuente<Map<String, ClassPhoto>> fotos = _Fuente();

  @override
  Stream<Map<String, ClassPhoto>> getClassPhotos(String userId) => fotos.stream;

  @override
  Future<bool> confirmAttendance(String bookingId) async {
    confirmadas.add(bookingId);
    return confirmarOk;
  }

  @override
  Future<bool> cancelBooking(String bookingId, String reason) async {
    canceladas.add((bookingId, reason));
    return cancelarOk;
  }
}

// Lunes 21 de diciembre de 2026, 12:00.
final _ahora = DateTime(2026, 12, 21, 12, 0);

Booking _reserva(
  String id, {
  required DateTime dia,
  String hora = '19:00',
  String instructor = 'Felipe Román',
  BookingStatus status = BookingStatus.confirmed,
  bool confirmada = false,
}) => Booking(
  id: id,
  userId: 'u1',
  userName: 'Ana',
  userEmail: 'ana@test.cl',
  scheduleId: 's$hora',
  scheduleTime: hora,
  scheduleType: 'Muay Thai',
  instructor: instructor,
  classDate: DateTime(dia.year, dia.month, dia.day),
  status: status,
  createdAt: DateTime(2026, 12, 1),
  userConfirmedAttendance: confirmada,
);

final _hoy = DateTime(2026, 12, 21);
final _ayer = DateTime(2026, 12, 20);
final _manana = DateTime(2026, 12, 22);
final _jueves = DateTime(2026, 12, 24);

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

class _Escenario {
  final _FakeBookingViewModel bookings = _FakeBookingViewModel();
  final bool conUsuario;
  final List<ClassSchedule> horarios;
  late DateTime Function() reloj;

  _Escenario({this.conUsuario = true, this.horarios = const []}) {
    reloj = () => _ahora;
  }

  Widget app() => MultiProvider(
    providers: [
      Provider<AuthViewModel>.value(
        value: _FakeAuthViewModel(conUsuario: conUsuario),
      ),
      Provider<BookingViewModel>.value(value: bookings),
      Provider<ClassScheduleViewModel>.value(
        value: _FakeScheduleViewModel(horarios),
      ),
    ],
    child: MaterialApp(home: MisClasesPage(ahora: () => reloj())),
  );
}

Future<_Escenario> _abrir(
  WidgetTester tester, {
  List<Booking>? reservas,
  List<ClassSchedule> horarios = const [],
}) async {
  final e = _Escenario(horarios: horarios);
  if (reservas != null) e.bookings.reservas.add(reservas);
  await tester.pumpWidget(e.app());
  await tester.pumpAndSettle();
  return e;
}

Future<void> _irA(WidgetTester tester, String pestana) async {
  await tester.tap(find.text(pestana.toUpperCase()));
  await tester.pumpAndSettle();
}

ClassSchedule _horario(String time, {List<int> dias = const [1]}) =>
    ClassSchedule(
      id: 'c$time',
      time: time,
      instructor: 'Felipe Román',
      type: 'Muay Thai',
      capacity: 30,
      daysOfWeek: dias,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  setUpAll(() async {
    // Los view models falsos no son ChangeNotifier reales: se inyectan con
    // Provider.value y se desactiva el chequeo de tipos "Listenable".
    Provider.debugCheckInvalidValueType = null;
    await cargarFuentesReales();
  });

  group('encabezado y pestañas', () {
    testWidgets('título, subtítulo con el número de próximas y selector', (
      tester,
    ) async {
      _telefono(tester);
      await _abrir(
        tester,
        reservas: [
          _reserva('a', dia: _hoy),
          _reserva('b', dia: _manana, hora: '07:00'),
          _reserva('c', dia: _ayer, status: BookingStatus.attended),
        ],
      );

      expect(find.text('MIS CLASES'), findsOneWidget);
      expect(find.text('2 próximas'), findsOneWidget);
      expect(find.byType(DashSegmented), findsOneWidget);
      expect(find.text('PRÓXIMAS'), findsOneWidget);
      expect(find.text('COMPLETADAS'), findsOneWidget);
      expect(find.text('CANCELADAS'), findsOneWidget);
      // Ya no hay AppBar ni TabBar.
      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(TabBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mientras cargan las reservas hay spinner', (tester) async {
      _telefono(tester);
      final e = _Escenario();
      await tester.pumpWidget(e.app());
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(find.byType(MisClasesCard), findsNothing);
      // El encabezado y el selector ya están.
      expect(find.text('MIS CLASES'), findsOneWidget);
    });

    testWidgets('cambiar de pestaña no vuelve a consultar las reservas', (
      tester,
    ) async {
      _telefono(tester);
      final e = await _abrir(tester, reservas: [_reserva('a', dia: _hoy)]);
      expect(e.bookings.reservas.suscripciones, 1);

      await _irA(tester, 'Completadas');
      await _irA(tester, 'Canceladas');
      await _irA(tester, 'Próximas');
      expect(e.bookings.reservas.suscripciones, 1);
    });

    testWidgets('sin usuario muestra el aviso', (tester) async {
      _telefono(tester);
      final e = _Escenario(conUsuario: false);
      await tester.pumpWidget(e.app());
      await tester.pumpAndSettle();
      expect(
        find.text('Debes iniciar sesión para ver tus clases'),
        findsOneWidget,
      );
    });
  });

  group('Próximas', () {
    testWidgets('agrupa por Hoy, Mañana y fecha con el bloque de fecha', (
      tester,
    ) async {
      _telefono(tester, alto: 1500);
      await _abrir(
        tester,
        reservas: [
          _reserva('c', dia: _jueves, hora: '19:30'),
          _reserva(
            'b',
            dia: _manana,
            hora: '07:00',
            instructor: 'Francisco Poveda',
          ),
          _reserva('a', dia: _hoy, hora: '19:00'),
        ],
      );

      expect(find.text('HOY'), findsOneWidget);
      expect(find.text('MAÑANA'), findsOneWidget);
      expect(find.text('JUEVES 24'), findsOneWidget);

      // Hora grande en 24 h y tipo de clase.
      expect(find.text('19:00'), findsOneWidget);
      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('19:30'), findsOneWidget);
      expect(find.text('MUAY THAI'), findsNWidgets(3));

      // Bloque de fecha.
      expect(find.text('LUN'), findsOneWidget);
      expect(find.text('21'), findsOneWidget);
      expect(find.text('MAR'), findsOneWidget);
      expect(find.text('22'), findsOneWidget);
      expect(find.text('JUE'), findsOneWidget);
      expect(find.text('24'), findsOneWidget);

      // Instructor con iniciales.
      expect(find.text('Francisco Poveda'), findsOneWidget);
      expect(find.text('FP'), findsOneWidget);

      // Un solo chip por tarjeta.
      expect(find.byType(MisClasesStatusChip), findsNWidgets(3));
      expect(find.text('AGENDADA'), findsNWidgets(3));

      // El orden vertical es cronológico.
      double y(String t) => tester.getTopLeft(find.text(t)).dy;
      expect(y('HOY') < y('MAÑANA'), isTrue);
      expect(y('MAÑANA') < y('JUEVES 24'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('clase de hoy antes de la ventana: candado con la hora', (
      tester,
    ) async {
      _telefono(tester);
      final e = await _abrir(
        tester,
        reservas: [_reserva('a', dia: _hoy, hora: '19:00')],
      );

      expect(find.text('DISPONIBLE DESDE LAS 18:45'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      expect(
        find.text('Cancelación no disponible (menos de 24 h)'),
        findsOneWidget,
      );
      expect(find.text('CANCELAR RESERVA'), findsNothing);

      // El botón bloqueado no confirma.
      await tester.tap(find.text('DISPONIBLE DESDE LAS 18:45'));
      await tester.pumpAndSettle();
      expect(e.bookings.confirmadas, isEmpty);
    });

    testWidgets('dentro de la ventana confirma la asistencia', (tester) async {
      _telefono(tester);
      final e = await _abrir(
        tester,
        reservas: [_reserva('a', dia: _hoy, hora: '12:10')],
      );

      expect(find.text('CONFIRMAR ASISTENCIA'), findsOneWidget);
      await tester.tap(find.text('CONFIRMAR ASISTENCIA'));
      await tester.pumpAndSettle();

      expect(e.bookings.confirmadas, ['a']);
      expect(find.text('Asistencia confirmada'), findsOneWidget);
    });

    testWidgets('si falla la confirmación no muestra el aviso de éxito', (
      tester,
    ) async {
      _telefono(tester);
      final e = _Escenario();
      e.bookings.confirmarOk = false;
      e.bookings.reservas.add([_reserva('a', dia: _hoy, hora: '12:10')]);
      await tester.pumpWidget(e.app());
      await tester.pumpAndSettle();

      await tester.tap(find.text('CONFIRMAR ASISTENCIA'));
      await tester.pumpAndSettle();

      expect(e.bookings.confirmadas, ['a']);
      expect(find.byType(SnackBar), findsNothing);
      // El botón vuelve a estar disponible.
      expect(find.text('CONFIRMAR ASISTENCIA'), findsOneWidget);
    });

    testWidgets('la primera clase del día cierra antes (usa los horarios)', (
      tester,
    ) async {
      _telefono(tester);
      // 10:30 es la primera clase del lunes: 10:30 + 60 + 15 = 11:45 < 12:00.
      await _abrir(
        tester,
        reservas: [_reserva('a', dia: _hoy, hora: '10:30')],
        horarios: [_horario('10:30'), _horario('19:00')],
      );
      expect(find.text('NO CONFIRMADA'), findsOneWidget);
      expect(find.text('CONFIRMAR ASISTENCIA'), findsNothing);
    });

    testWidgets('sin horarios se asume clase estándar de 90 min', (
      tester,
    ) async {
      _telefono(tester);
      await _abrir(
        tester,
        reservas: [_reserva('a', dia: _hoy, hora: '10:30')],
      );
      // 10:30 + 90 + 15 = 12:15 > 12:00: la ventana sigue abierta.
      expect(find.text('CONFIRMAR ASISTENCIA'), findsOneWidget);
      expect(find.text('NO CONFIRMADA'), findsNothing);
    });

    testWidgets('por aprobar de hoy: chip ámbar y sin acciones', (
      tester,
    ) async {
      _telefono(tester);
      await _abrir(
        tester,
        reservas: [
          _reserva('a', dia: _hoy, status: BookingStatus.pendingApproval),
        ],
      );
      expect(find.text('POR APROBAR'), findsOneWidget);
      expect(find.text('2 próximas'), findsNothing);
      expect(find.text('1 próxima'), findsOneWidget);
      expect(find.byType(MisClasesActionButton), findsNothing);
      expect(find.byType(DashButton), findsNothing);
    });

    testWidgets('ya confirmada por el alumno: chip Confirmada', (tester) async {
      _telefono(tester);
      await _abrir(
        tester,
        reservas: [_reserva('a', dia: _hoy, hora: '12:10', confirmada: true)],
      );
      expect(find.text('CONFIRMADA'), findsOneWidget);
      expect(find.text('CONFIRMAR ASISTENCIA'), findsNothing);
    });

    testWidgets('sin clases próximas: estado vacío', (tester) async {
      _telefono(tester);
      await _abrir(tester, reservas: const []);
      expect(find.text('No tienes clases próximas'), findsOneWidget);
      expect(find.text('0 próximas'), findsOneWidget);
    });
  });

  group('cancelar reserva', () {
    testWidgets('con menos de 24 h la nota reemplaza al botón', (tester) async {
      _telefono(tester);
      // Mañana 07:00 son 19 h desde el lunes a las 12:00.
      await _abrir(
        tester,
        reservas: [_reserva('a', dia: _manana, hora: '07:00')],
      );
      expect(
        find.text('Cancelación no disponible (menos de 24 h)'),
        findsOneWidget,
      );
      expect(find.text('CANCELAR RESERVA'), findsNothing);
    });

    testWidgets('confirmar en la hoja cancela y avisa', (tester) async {
      _telefono(tester);
      final e = await _abrir(
        tester,
        reservas: [_reserva('a', dia: _jueves, hora: '19:00')],
      );

      await tester.tap(find.text('CANCELAR RESERVA'));
      await tester.pumpAndSettle();

      // Hoja de confirmación con el mismo texto de siempre.
      expect(
        find.text(
          '¿Estás seguro de cancelar tu clase de Muay Thai del 24 dic 2026 a las 7:00 PM?\n\n'
          'Faltan 79 horas para tu clase.',
        ),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('SÍ, CANCELAR'), findsOneWidget);
      expect(find.text('NO'), findsOneWidget);
      expect(e.bookings.canceladas, isEmpty);

      await tester.tap(find.text('SÍ, CANCELAR'));
      await tester.pumpAndSettle();

      expect(e.bookings.canceladas, [('a', 'Cancelado por el usuario')]);
      expect(find.text('Reserva cancelada exitosamente'), findsOneWidget);
      expect(find.text('SÍ, CANCELAR'), findsNothing);
    });

    testWidgets('elegir No no cancela', (tester) async {
      _telefono(tester);
      final e = await _abrir(
        tester,
        reservas: [_reserva('a', dia: _jueves, hora: '19:00')],
      );

      await tester.tap(find.text('CANCELAR RESERVA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('NO'));
      await tester.pumpAndSettle();

      expect(e.bookings.canceladas, isEmpty);
      expect(find.text('SÍ, CANCELAR'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('cerrar la hoja deslizándola tampoco cancela', (tester) async {
      _telefono(tester);
      final e = await _abrir(
        tester,
        reservas: [_reserva('a', dia: _jueves, hora: '19:00')],
      );

      await tester.tap(find.text('CANCELAR RESERVA'));
      await tester.pumpAndSettle();
      // Toca el velo, lejos de la hoja.
      await tester.tapAt(const Offset(187, 20));
      await tester.pumpAndSettle();

      expect(e.bookings.canceladas, isEmpty);
      expect(find.text('SÍ, CANCELAR'), findsNothing);
    });

    testWidgets('si falla muestra el error del view model', (tester) async {
      _telefono(tester);
      final e = _Escenario();
      e.bookings.cancelarOk = false;
      e.bookings.reservas.add([_reserva('a', dia: _jueves, hora: '19:00')]);
      await tester.pumpWidget(e.app());
      await tester.pumpAndSettle();

      await tester.tap(find.text('CANCELAR RESERVA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SÍ, CANCELAR'));
      await tester.pumpAndSettle();

      expect(find.text('Error simulado'), findsOneWidget);
    });

    testWidgets(
      'si entre tanto faltan menos de 24 h, la hoja explica que no se puede',
      (tester) async {
        _telefono(tester);
        final e = await _abrir(
          tester,
          reservas: [_reserva('a', dia: _jueves, hora: '19:00')],
        );
        // Pasan los días y la tarjeta (todavía con el botón) se toca tarde:
        // quedan 5 horas para la clase.
        e.reloj = () => DateTime(2026, 12, 24, 14, 0);

        await tester.tap(find.text('CANCELAR RESERVA'));
        await tester.pumpAndSettle();

        expect(find.text('NO SE PUEDE CANCELAR'), findsOneWidget);
        expect(
          find.text(
            'Para cancelar una clase debes hacerlo con al menos 24 horas de anticipación.\n\n'
            'Tu clase es el 24 dic 2026 a las 7:00 PM.\n\n'
            'Faltan 5 horas para tu clase.',
          ),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);

        await tester.tap(find.text('ENTENDIDO'));
        await tester.pumpAndSettle();
        expect(find.text('NO SE PUEDE CANCELAR'), findsNothing);
        expect(e.bookings.canceladas, isEmpty);
      },
    );
  });

  group('Completadas y Canceladas', () {
    final historial = [
      _reserva('a', dia: _ayer, status: BookingStatus.attended),
      _reserva('b', dia: _ayer, hora: '07:00', status: BookingStatus.noShow),
      _reserva('c', dia: _ayer, hora: '20:30', status: BookingStatus.rejected),
      _reserva('d', dia: _jueves, status: BookingStatus.cancelled),
      _reserva('e', dia: _manana),
    ];

    testWidgets('Completadas: asistió, no asistió y rechazada, sin acciones', (
      tester,
    ) async {
      _telefono(tester, alto: 1200);
      await _abrir(tester, reservas: historial);
      await _irA(tester, 'Completadas');

      expect(find.text('ASISTIÓ'), findsOneWidget);
      expect(find.text('NO ASISTIÓ'), findsOneWidget);
      expect(find.text('RECHAZADA'), findsOneWidget);
      expect(find.text('CANCELADA'), findsNothing);
      expect(find.byType(MisClasesCard), findsNWidgets(3));
      expect(find.byType(MisClasesActionButton), findsNothing);
      expect(find.byType(DashButton), findsNothing);
      // La más reciente primero.
      double y(String t) => tester.getTopLeft(find.text(t)).dy;
      expect(y('07:00') > y('19:00'), isTrue);
      expect(y('19:00') > y('20:30'), isTrue);
    });

    testWidgets('la foto aparece solo en la clase a la que asistió', (
      tester,
    ) async {
      final e = await _abrir(
        tester,
        reservas: [
          _reserva('a', dia: _ayer, status: BookingStatus.attended),
          _reserva(
            'b',
            dia: _ayer,
            hora: '08:00',
            status: BookingStatus.noShow,
          ),
        ],
      );
      await _irA(tester, 'Completadas');
      expect(find.byType(ClassPhotoFrame), findsNothing);

      e.bookings.fotos.add({
        for (final id in ['s19:00_2026-12-20', 's08:00_2026-12-20'])
          id: ClassPhoto(id: id, url: 'https://x/$id.jpg'),
      });
      await tester.pumpAndSettle();
      expect(find.byType(ClassPhotoFrame), findsOneWidget);
      expect(find.text('Domingo 20 de diciembre · 19:00'), findsOneWidget);
      expect(find.text('COMPARTIR'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Un fallo al cargar las fotos no afecta a las clases.
      e.bookings.fotos.addError(Exception('permission-denied'));
      await tester.pumpAndSettle();
      expect(find.text('19:00'), findsOneWidget);
    });

    testWidgets('Canceladas: solo las canceladas, con chip gris', (
      tester,
    ) async {
      _telefono(tester);
      await _abrir(tester, reservas: historial);
      await _irA(tester, 'Canceladas');

      expect(find.text('CANCELADA'), findsOneWidget);
      expect(find.byType(MisClasesCard), findsOneWidget);
      expect(find.byType(DashButton), findsNothing);
    });

    testWidgets('pestañas sin reservas muestran su mensaje', (tester) async {
      _telefono(tester);
      await _abrir(tester, reservas: [_reserva('a', dia: _manana)]);

      await _irA(tester, 'Completadas');
      expect(find.text('Aún no has completado ninguna clase'), findsOneWidget);
      await _irA(tester, 'Canceladas');
      expect(find.text('No tienes clases canceladas'), findsOneWidget);
    });
  });

  group('error al cargar', () {
    testWidgets('mensaje amable sin el error técnico', (tester) async {
      _telefono(tester);
      final e = _Escenario();
      e.bookings.reservas.addError('[cloud_firestore/unavailable] caído');
      await tester.pumpWidget(e.app());
      await tester.pumpAndSettle();

      expect(find.text('Error al cargar clases'), findsOneWidget);
      expect(
        find.textContaining('No pudimos cargar tus clases'),
        findsOneWidget,
      );
      expect(find.textContaining('cloud_firestore'), findsNothing);
      expect(find.textContaining('Necesitas crear un índice'), findsNothing);
      // El encabezado y el selector siguen visibles.
      expect(find.text('MIS CLASES'), findsOneWidget);
      expect(find.byType(DashSegmented), findsOneWidget);
    });

    testWidgets('si falta un índice muestra su pista, pero no el error', (
      tester,
    ) async {
      _telefono(tester);
      final e = _Escenario();
      e.bookings.reservas.addError('The query requires an index');
      await tester.pumpWidget(e.app());
      await tester.pumpAndSettle();

      expect(find.textContaining('Necesitas crear un índice'), findsOneWidget);
      expect(find.text('The query requires an index'), findsNothing);
    });
  });

  group('diseño angosto', () {
    for (final ancho in [320.0, 375.0]) {
      testWidgets('sin overflow a $ancho pt', (tester) async {
        _telefono(tester, ancho: ancho, alto: 700);
        await _abrir(
          tester,
          reservas: [
            _reserva(
              'a',
              dia: _hoy,
              hora: '19:00',
              instructor: 'Francisco Alejandro Poveda Contreras',
            ),
            _reserva('b', dia: _hoy, hora: '12:10'),
            _reserva('c', dia: _jueves),
            _reserva('d', dia: _hoy, status: BookingStatus.pendingApproval),
            _reserva('e', dia: _ayer, status: BookingStatus.noShow),
          ],
        );
        expect(tester.takeException(), isNull);

        await _irA(tester, 'Completadas');
        expect(tester.takeException(), isNull);
      });
    }
  });
}
