import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_clases_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/viewmodels/admin_clases_viewmodel.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_alumnos_logic.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_clases_widgets.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/class_photos/models/class_photo.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

/// ViewModel de prueba: no toca Firebase. Registra las llamadas que haría
/// la pantalla.
class FakeAdminClasesViewModel extends ChangeNotifier
    implements AdminClasesViewModel {
  FakeAdminClasesViewModel(this._selected);

  DateTime _selected;
  final llamadas = <String>[];

  List<ClassSchedule> schedules = [];
  Set<String> disabled = {};
  Map<String, List<Booking>> bookings = {};
  Stream<List<ClassSchedule>>? schedulesOverride;
  Object? falla;

  @override
  bool loading = false;
  @override
  String? errorMsg;

  @override
  DateTime get selectedDate => _selected;

  @override
  void selectDate(DateTime date) {
    llamadas.add('selectDate:${date.year}-${date.month}-${date.day}');
    _selected = date;
    notifyListeners();
  }

  @override
  void changeDate(int days) {
    llamadas.add('changeDate:$days');
    _selected = DateTime(_selected.year, _selected.month, _selected.day + days);
    notifyListeners();
  }

  @override
  void goToToday() {
    llamadas.add('goToToday');
    _selected = DateTime(2026, 12, 21, 20, 3);
    notifyListeners();
  }

  @override
  Stream<List<ClassSchedule>> getSchedules() =>
      schedulesOverride ?? Stream.value(schedules);

  @override
  Stream<List<Booking>> getClassBookings(String scheduleId) =>
      Stream.value(bookings[scheduleId] ?? const []);

  Map<String, ClassPhoto> fotos = {};

  @override
  Stream<ClassPhoto?> getClassPhoto(String scheduleId, DateTime date) =>
      Stream.multi((c) => c.add(fotos[ClassPhoto.idFor(scheduleId, date)]));

  @override
  Future<void> removeClassPhoto(ClassPhoto photo) async {
    llamadas.add('removePhoto:${photo.id}');
  }

  @override
  Stream<Set<String>> getDisabledScheduleIds() => Stream.value(disabled);

  @override
  Future<void> disableScheduleForSelectedDate(
    String scheduleId, {
    String? reason,
  }) async {
    if (falla != null) throw falla!;
    llamadas.add('disable:$scheduleId:${reason ?? ''}');
  }

  @override
  Future<void> enableScheduleForSelectedDate(String scheduleId) async {
    if (falla != null) throw falla!;
    llamadas.add('enable:$scheduleId');
  }

  @override
  Future<void> markAttendance(String bookingId) async {
    if (falla != null) throw falla!;
    llamadas.add('attend:$bookingId');
  }

  @override
  Future<void> markNoShow(String bookingId) async {
    llamadas.add('noShow:$bookingId');
  }

  List<AlumnoItem> alumnos = [];

  @override
  Future<List<AlumnoItem>> getAlumnos() async => alumnos;

  @override
  Future<void> addAttendee(ClassSchedule schedule, AlumnoItem alumno) async {
    if (falla != null) throw falla!;
    llamadas.add('add:${schedule.id}:${alumno.id}');
  }

  @override
  Future<void> markAllAttended(List<Booking> bookings) async {
    llamadas.add('all:${bookings.map((b) => b.id).join(',')}');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Carga las fuentes reales para que el layout de prueba se parezca al de un
/// teléfono (sin esto Flutter usa Ahem, donde cada letra mide 1 em y todo
/// "desborda"). Barlow Condensed viene del proyecto; Roboto, del SDK.
Future<void> _cargarFuentes() async {
  final barlow = FontLoader('BarlowCondensed')
    ..addFont(rootBundle.load('assets/fonts/BarlowCondensed-Bold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BarlowCondensed-ExtraBold.ttf'));
  await barlow.load();

  final raiz = Platform.environment['FLUTTER_ROOT'];
  if (raiz == null) return;
  final roboto = FontLoader('Roboto');
  var hay = false;
  for (final peso in ['Regular', 'Medium', 'Bold']) {
    final archivo = File(
      '$raiz/bin/cache/artifacts/material_fonts/Roboto-$peso.ttf',
    );
    if (archivo.existsSync()) {
      roboto.addFont(
        Future.value(ByteData.sublistView(archivo.readAsBytesSync())),
      );
      hay = true;
    }
  }
  if (hay) await roboto.load();
}

final _lunes = DateTime(2026, 12, 21, 20, 3);

ClassSchedule _horario(
  String id,
  String hora, {
  String instructor = 'Francisco Poveda',
  int cupo = 30,
  List<int> dias = const [1, 2, 3, 4, 5, 6],
}) => ClassSchedule(
  id: id,
  time: hora,
  instructor: instructor,
  type: 'Muay Thai',
  capacity: cupo,
  daysOfWeek: dias,
  createdAt: DateTime(2026, 1, 1),
);

Booking _reserva(
  String id,
  String scheduleId,
  String nombre,
  BookingStatus status, {
  bool confirmo = false,
}) => Booking(
  id: id,
  userId: 'u$id',
  userName: nombre,
  userEmail: '$id@a.cl',
  scheduleId: scheduleId,
  scheduleTime: '20:00',
  scheduleType: 'Muay Thai',
  instructor: 'Felipe Román',
  classDate: DateTime(2026, 12, 21),
  status: status,
  createdAt: DateTime(2026, 12, 1),
  userConfirmedAttendance: confirmo,
);

/// Lunes 21 dic 2026, 20:03: cinco clases terminadas y la de las 20:00 en
/// curso (el caso del mockup).
FakeAdminClasesViewModel _vmDelMockup() {
  final vm = FakeAdminClasesViewModel(_lunes);
  vm.schedules = [
    _horario('s0700', '07:00'),
    _horario('s0800', '08:00', instructor: 'Felipe Román'),
    _horario('s0930', '09:30'),
    _horario('s1500', '15:00', instructor: 'Felipe Román'),
    _horario('s1830', '18:30'),
    _horario('s2000', '20:00', instructor: 'Felipe Román'),
  ];
  vm.bookings = {
    's0700': [
      for (var i = 0; i < 12; i++)
        _reserva('a$i', 's0700', 'Alumno $i', BookingStatus.attended),
    ],
    's2000': [
      _reserva('b1', 's2000', 'Diego Merino', BookingStatus.attended),
      _reserva('b2', 's2000', 'Nicolás Lizama', BookingStatus.pendingApproval),
      _reserva('b3', 's2000', 'Valentina Soto', BookingStatus.confirmed),
      _reserva(
        'b4',
        's2000',
        'Matías Fuentes',
        BookingStatus.confirmed,
        confirmo: true,
      ),
      _reserva('b5', 's2000', 'Camila Rojas', BookingStatus.cancelled),
    ],
  };
  return vm;
}

Future<void> _montar(
  WidgetTester tester,
  FakeAdminClasesViewModel vm, {
  Stream<List<ClassSchedule>>? semana,
  DateTime? ahora,
}) async {
  // 375 pt de ancho (referencia del diseño) y alto de sobra para que la
  // lista expandida quepa sin scroll.
  tester.view.physicalSize = const Size(1125, 9000);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: AdminClasesPage(
        viewModel: vm,
        horariosSemana: semana ?? Stream.value(vm.schedules),
        reloj: () => ahora ?? _lunes,
      ),
    ),
  );
  // initializeDateFormatting + primer evento de los streams.
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(_cargarFuentes);

  group('Gestión de Clases: estructura y estados', () {
    testWidgets('cabecera, fecha larga, resumen y clase en curso', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      expect(find.text('CLASES'), findsOneWidget);
      expect(find.text('Gestión del día'), findsOneWidget);
      expect(find.text('LUNES 21 DE DICIEMBRE'), findsOneWidget);
      expect(find.text('5 de 6 completadas'), findsOneWidget);

      // Clase en curso: tarjeta grande con chip y acciones.
      expect(find.text('20:00'), findsOneWidget);
      expect(find.text('EN CURSO'), findsOneWidget);
      expect(find.text('PASAR LISTA'), findsOneWidget);
      expect(find.text('SUSPENDER'), findsOneWidget);
      expect(find.text('Prof. Felipe Román'), findsOneWidget);
      expect(find.text('2/30'), findsOneWidget); // 2 asistieron de cupo 30
      expect(find.text('4 inscritos'), findsOneWidget);

      // Todavía no se muestra la lista de alumnos.
      expect(find.text('ALUMNOS INSCRITOS'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('clases terminadas: filas compactas con asistentes/cupo', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('12/30'), findsOneWidget);
      expect(find.text('0/30'), findsNWidgets(4)); // 08, 09:30, 15 y 18:30
      expect(find.text('Francisco Poveda'), findsWidgets);
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(5));
      // Las terminadas no muestran chip ni botones.
      expect(find.text('COMPLETADA'), findsNothing);
      expect(find.text('PASAR LISTA'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('clase futura: fila con PRÓXIMA y sin tarjeta grande', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      vm.schedules = [..._vmDelMockup().schedules, _horario('s2200', '22:00')];
      await _montar(tester, vm);

      expect(find.text('22:00'), findsOneWidget);
      expect(find.text('PRÓXIMA'), findsOneWidget);
      expect(find.text('5 de 7 completadas'), findsOneWidget);
    });

    testWidgets('clase suspendida: atenuada con SUSPENDIDA y reactivable', (
      tester,
    ) async {
      final vm = _vmDelMockup()..disabled = {'s1500'};
      await _montar(tester, vm);

      expect(find.text('SUSPENDIDA'), findsOneWidget);
      // Suspendida no cuenta como clase del día: 4 de 5.
      expect(find.text('4 de 5 completadas'), findsOneWidget);

      await tester.tap(find.byTooltip('Rehabilitar en esta fecha'));
      await tester.pumpAndSettle();
      expect(find.text('Rehabilitar clase'), findsOneWidget);
      expect(
        find.textContaining('La clase de las 15:00 volverá a estar disponible'),
        findsOneWidget,
      );

      await tester.tap(find.text('Rehabilitar'));
      await tester.pumpAndSettle();
      expect(vm.llamadas, contains('enable:s1500'));
      expect(find.text('Clase de las 15:00 rehabilitada'), findsOneWidget);
    });

    testWidgets('cancelar el diálogo de rehabilitar no hace nada', (
      tester,
    ) async {
      final vm = _vmDelMockup()..disabled = {'s1500'};
      await _montar(tester, vm);

      await tester.tap(find.byTooltip('Rehabilitar en esta fecha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(vm.llamadas.where((l) => l.startsWith('enable')), isEmpty);
    });

    testWidgets('cargando: marcadores de posición', (tester) async {
      final vm = _vmDelMockup();
      final controller = StreamController<List<ClassSchedule>>();
      addTearDown(controller.close);
      vm.schedulesOverride = controller.stream;
      await _montar(tester, vm);

      expect(find.byType(AdminClasesSkeleton), findsOneWidget);
      expect(find.text('LUNES 21 DE DICIEMBRE'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin horarios: mensaje vacío', (tester) async {
      final vm = FakeAdminClasesViewModel(_lunes);
      await _montar(tester, vm);

      expect(find.text('No hay horarios configurados'), findsOneWidget);
      expect(find.byType(AdminClaseRow), findsNothing);
    });

    testWidgets('error de carga: mensaje con el detalle', (tester) async {
      final vm = _vmDelMockup();
      vm.schedulesOverride = Stream.error('boom');
      await _montar(tester, vm);

      expect(find.text('No se pudieron cargar las clases'), findsOneWidget);
      expect(find.text('Error: boom'), findsOneWidget);
    });

    testWidgets('layout sin overflow con todo expandido a 375 pt', (
      tester,
    ) async {
      final vm = _vmDelMockup()..disabled = {'s1500'};
      await _montar(tester, vm);

      await tester.tap(find.text('PASAR LISTA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('07:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15:00'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('Gestión de Clases: lista de alumnos y acciones', () {
    testWidgets('PASAR LISTA muestra los alumnos y OCULTAR LISTA los oculta', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      await tester.tap(find.text('PASAR LISTA'));
      await tester.pumpAndSettle();

      expect(find.text('ALUMNOS INSCRITOS'), findsOneWidget);
      expect(find.text('Diego Merino'), findsOneWidget);
      expect(find.text('Valentina Soto'), findsOneWidget);
      expect(find.text('DM'), findsWidgets); // avatar con iniciales
      expect(find.text('Asistió'), findsNWidgets(2)); // b1 y b2
      expect(find.text('Canceló'), findsOneWidget);
      expect(find.text('Sin confirmar'), findsNWidgets(2)); // b3 y b4
      expect(find.text('OCULTAR LISTA'), findsOneWidget);

      await tester.tap(find.text('OCULTAR LISTA'));
      await tester.pumpAndSettle();
      expect(find.text('ALUMNOS INSCRITOS'), findsNothing);
      expect(find.text('PASAR LISTA'), findsOneWidget);
    });

    testWidgets('tocar una fila la expande con sus alumnos', (tester) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      await tester.tap(find.text('07:00'));
      await tester.pumpAndSettle();

      expect(find.text('ALUMNOS INSCRITOS'), findsOneWidget);
      expect(find.text('Alumno 0'), findsOneWidget);
      // Tarjeta grande de una clase terminada: chip COMPLETADA.
      expect(find.text('COMPLETADA'), findsOneWidget);

      // Tocar el resumen la vuelve a colapsar.
      await tester.tap(find.text('MUAY THAI').first);
      await tester.pumpAndSettle();
      expect(find.text('ALUMNOS INSCRITOS'), findsNothing);
      expect(find.text('COMPLETADA'), findsNothing);
    });

    testWidgets('sin alumnos inscritos muestra el aviso', (tester) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      await tester.tap(find.text('08:00'));
      await tester.pumpAndSettle();
      expect(
        find.text('No hay alumnos inscritos en esta clase'),
        findsOneWidget,
      );
      expect(find.text('Sin inscritos'), findsOneWidget);
    });

    testWidgets('se puede marcar y corregir a cualquier alumno', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);
      await tester.tap(find.text('PASAR LISTA'));
      await tester.pumpAndSettle();

      final asistio = find.byTooltip('Marcar que asistió');
      final falto = find.byTooltip('Marcar que no asistió');
      // b1..b5; la cancelada (b5) solo puede pasar a asistida.
      expect(asistio, findsNWidgets(5));
      expect(falto, findsNWidgets(4));

      // Corregir a uno ya marcado como asistido.
      await tester.tap(falto.first);
      await tester.pump();
      expect(vm.llamadas, contains('noShow:b1'));

      // Marcar a uno que no confirmó y a uno que canceló pero fue.
      await tester.tap(asistio.at(2));
      await tester.tap(asistio.last);
      await tester.pump();
      expect(vm.llamadas, containsAll(['attend:b3', 'attend:b5']));

      // Tocar la marca vigente no escribe de nuevo.
      await tester.tap(asistio.first);
      await tester.pump();
      expect(vm.llamadas, isNot(contains('attend:b1')));
    });

    group('agregar alumno', () {
      AlumnoItem alumno(String id, String nombre) => AlumnoItem(
        id: id,
        name: nombre,
        email: '$id@a.cl',
        rawEmail: '$id@a.cl',
        status: AlumnoStatus.active,
      );

      Future<FakeAdminClasesViewModel> abrirHoja(WidgetTester tester) async {
        final vm = _vmDelMockup()
          ..alumnos = [
            alumno('ub1', 'Diego Merino'), // ya está en la clase
            alumno('ub5', 'Camila Rojas'), // había cancelado
            alumno('u99', 'Alba Ñungo'),
          ];
        await _montar(tester, vm);
        await tester.tap(find.text('PASAR LISTA'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Agregar alumno'));
        await tester.pumpAndSettle();
        return vm;
      }

      testWidgets('ofrece solo a quienes no están en la clase', (tester) async {
        await abrirHoja(tester);
        expect(find.text('AGREGAR ALUMNO'), findsOneWidget);
        expect(find.text('ub1@a.cl'), findsNothing);
        expect(find.text('ub5@a.cl'), findsOneWidget);
        expect(find.text('u99@a.cl'), findsOneWidget);
      });

      testWidgets('busca sin tildes y lo agrega como asistido', (tester) async {
        final vm = await abrirHoja(tester);
        await tester.enterText(find.byType(TextField), 'nungo');
        await tester.pumpAndSettle();
        expect(find.text('ub5@a.cl'), findsNothing);

        await tester.tap(find.text('Alba Ñungo'));
        await tester.pumpAndSettle();
        expect(vm.llamadas, contains('add:s2000:u99'));
        expect(find.text('Alba Ñungo quedó como asistido'), findsOneWidget);
      });

      testWidgets('si había cancelado, reutiliza su reserva', (tester) async {
        final vm = await abrirHoja(tester);
        await tester.tap(find.text('ub5@a.cl'));
        await tester.pumpAndSettle();
        expect(vm.llamadas, contains('attend:b5'));
        expect(vm.llamadas.where((l) => l.startsWith('add')), isEmpty);
      });

      testWidgets('si falla avisa con un mensaje claro', (tester) async {
        final vm = await abrirHoja(tester);
        vm.falla = Exception('permission-denied');
        await tester.tap(find.text('Alba Ñungo'));
        await tester.pumpAndSettle();
        expect(
          find.text('No se pudo agregar. Inténtalo de nuevo.'),
          findsOneWidget,
        );
      });

      testWidgets('no se ofrece antes de que empiece la clase', (tester) async {
        await _montar(
          tester,
          _vmDelMockup(),
          ahora: DateTime(2026, 12, 21, 12),
        );
        await tester.tap(find.text('20:00'));
        await tester.pumpAndSettle();
        expect(find.text('ALUMNOS INSCRITOS'), findsOneWidget);
        expect(find.text('Agregar alumno'), findsNothing);
      });
    });

    testWidgets('foto: se pide en las dictadas y no en las próximas', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      vm.schedules = [...vm.schedules, _horario('s2200', '22:00')];
      await _montar(tester, vm);
      expect(find.text('SUBE LA FOTO DE LA CLASE'), findsNothing);

      await tester.tap(find.text('22:00'));
      await tester.pumpAndSettle();
      expect(find.text('ALUMNOS INSCRITOS'), findsOneWidget);
      expect(find.text('SUBE LA FOTO DE LA CLASE'), findsNothing);

      await tester.tap(find.text('07:00'));
      await tester.pumpAndSettle();
      expect(find.text('SUBE LA FOTO DE LA CLASE'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con foto: queda sobre la lista y se puede quitar', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      vm.fotos = {
        's2000_2026-12-21': const ClassPhoto(
          id: 's2000_2026-12-21',
          url: 'https://x/foto.jpg',
          uploadedByName: 'Felipe Román',
        ),
      };
      await _montar(tester, vm);
      await tester.tap(find.text('PASAR LISTA'));
      await tester.pumpAndSettle();

      expect(find.text('¿QUIÉN VINO?'), findsOneWidget);
      expect(find.text('Lunes 21 de diciembre · 20:00'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('COMPARTIR FOTO')).dy,
        lessThan(tester.getTopLeft(find.text('¿QUIÉN VINO?')).dy),
      );

      await tester.tap(find.byTooltip('Cambiar o quitar la foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('QUITAR FOTO'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SÍ, QUITAR'));
      await tester.pumpAndSettle();
      expect(vm.llamadas, contains('removePhoto:s2000_2026-12-21'));

      // Ocultar y volver a abrir la lista la sigue mostrando.
      await tester.tap(find.text('OCULTAR LISTA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PASAR LISTA'));
      await tester.pumpAndSettle();
      expect(find.text('COMPARTIR FOTO'), findsOneWidget);
    });

    testWidgets('error al marcar asistencia muestra snackbar', (tester) async {
      final vm = _vmDelMockup()..falla = Exception('sin permiso');
      await _montar(tester, vm);
      await tester.tap(find.text('PASAR LISTA'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Marcar que asistió').at(2));
      await tester.pump();
      await tester.pump();
      expect(
        find.textContaining('Error: Exception: sin permiso'),
        findsOneWidget,
      );
    });

    testWidgets('confirmar a todos pide confirmación y llama al ViewModel', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);
      await tester.tap(find.text('PASAR LISTA'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Confirmar todos (asistieron)'));
      await tester.tap(find.text('Confirmar todos (asistieron)'));
      await tester.pumpAndSettle();
      expect(find.text('¿Confirmar a todos?'), findsOneWidget);

      await tester.tap(find.text('Confirmar todos'));
      await tester.pumpAndSettle();
      expect(vm.llamadas, contains('all:b1,b2,b3,b4,b5'));
      expect(find.text('Todos confirmados como asistidos'), findsOneWidget);
    });

    testWidgets('cancelar "confirmar a todos" no escribe', (tester) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);
      await tester.tap(find.text('PASAR LISTA'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Confirmar todos (asistieron)'));
      await tester.tap(find.text('Confirmar todos (asistieron)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(vm.llamadas.where((l) => l.startsWith('all')), isEmpty);
    });

    testWidgets('SUSPENDER abre el diálogo, envía el motivo y avisa', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      await tester.tap(find.text('SUSPENDER'));
      await tester.pumpAndSettle();
      expect(find.text('Suspender clase'), findsOneWidget);
      expect(
        find.textContaining('Se suspenderá la clase de las 20:00'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextFormField), 'Pelea');
      await tester.tap(find.text('Suspender'));
      await tester.pumpAndSettle();

      expect(vm.llamadas, contains('disable:s2000:Pelea'));
      expect(
        find.text('Clase de las 20:00 suspendida para el 21 dic 2026'),
        findsOneWidget,
      );
    });

    testWidgets('el motivo se limita a 120 caracteres', (tester) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      await tester.tap(find.text('SUSPENDER'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'x' * 500);
      await tester.tap(find.text('Suspender'));
      await tester.pumpAndSettle();

      expect(vm.llamadas, contains('disable:s2000:${'x' * 120}'));
    });

    testWidgets('clase suspendida expandida ofrece REHABILITAR', (
      tester,
    ) async {
      final vm = _vmDelMockup()..disabled = {'s1500'};
      await _montar(tester, vm);

      await tester.tap(find.text('15:00'));
      await tester.pumpAndSettle();
      expect(find.text('REHABILITAR'), findsOneWidget);
      // El único SUSPENDER es el de la clase en curso.
      expect(find.text('SUSPENDER'), findsOneWidget);
    });

    testWidgets('error al suspender muestra snackbar', (tester) async {
      final vm = _vmDelMockup()..falla = Exception('sin red');
      await _montar(tester, vm);

      await tester.tap(find.text('SUSPENDER'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suspender'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Error al suspender: Exception: sin red'),
        findsOneWidget,
      );
    });
  });

  group('Gestión de Clases: navegación de fecha', () {
    testWidgets('la tira muestra la semana, HOY y los días sin clases', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      final tira = tester.widget<DashDayStrip>(find.byType(DashDayStrip));
      expect(tira.days.map((d) => d.date.day), [21, 22, 23, 24, 25, 26, 27]);
      expect(tira.days.first.label, 'HOY');
      expect(tira.days.first.selected, isTrue);
      // Hay clases de lunes a sábado (25/12 feriado usa horario del sábado).
      expect(tira.days[6].disabled, isTrue);
      expect(tira.days.take(6).any((d) => d.disabled), isFalse);
      expect(find.text('HOY'), findsOneWidget);
    });

    testWidgets('tocar un día lo selecciona', (tester) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      await tester.tap(find.text('23'));
      await tester.pump();
      expect(vm.llamadas, contains('selectDate:2026-12-23'));
      expect(vm.selectedDate, DateTime(2026, 12, 23));
    });

    testWidgets('las flechas avanzan y retroceden de a un día', (tester) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      await tester.tap(find.byTooltip('Día siguiente'));
      await tester.pump();
      expect(vm.llamadas, contains('changeDate:1'));
      expect(find.text('MARTES 22 DE DICIEMBRE'), findsOneWidget);

      await tester.tap(find.byTooltip('Día anterior'));
      await tester.pump();
      expect(vm.llamadas, contains('changeDate:-1'));
      expect(find.text('LUNES 21 DE DICIEMBRE'), findsOneWidget);
    });

    testWidgets('deslizar la tira cambia de semana', (tester) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      await tester.fling(
        find.byType(DashDayStrip),
        const Offset(-300, 0),
        1200,
      );
      await tester.pump();
      await tester.pump();
      expect(vm.llamadas, contains('selectDate:2026-12-28'));
      final tira = tester.widget<DashDayStrip>(find.byType(DashDayStrip));
      expect(tira.days.first.date, DateTime(2026, 12, 28));

      await tester.fling(find.byType(DashDayStrip), const Offset(300, 0), 1200);
      await tester.pump();
      await tester.pump();
      expect(vm.llamadas, contains('selectDate:2026-12-21'));
    });

    testWidgets('en otro día aparece "Ir a hoy" y vuelve a hoy', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      // Hoy: sin acción de cabecera.
      expect(find.byTooltip('Ir a hoy'), findsNothing);

      await tester.tap(find.text('23'));
      await tester.pump();
      await tester.pump();
      expect(find.byTooltip('Ir a hoy'), findsOneWidget);

      await tester.tap(find.byTooltip('Ir a hoy'));
      await tester.pump();
      expect(vm.llamadas, contains('goToToday'));
      await tester.pump();
      expect(find.byTooltip('Ir a hoy'), findsNothing);
    });

    testWidgets('un día pasado: todas completadas y ninguna en curso', (
      tester,
    ) async {
      final vm = _vmDelMockup();
      await _montar(tester, vm);

      await tester.tap(find.byTooltip('Día anterior'));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text('DOMINGO 20 DE DICIEMBRE'), findsOneWidget);
      expect(find.text('6 de 6 completadas'), findsOneWidget);
      expect(find.text('EN CURSO'), findsNothing);
      expect(find.text('PASAR LISTA'), findsNothing);
    });
  });
}
