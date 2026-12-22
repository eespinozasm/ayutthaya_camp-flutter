import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_reportes_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/viewmodels/admin_reportes_viewmodel.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_reportes_logic.dart';

/// VM con streams controlados por el test: permite contar cuántas veces se
/// pide cada reporte y si la suscripción se pausa al ocultar la pestaña.
class _FakeVm extends AdminReportesViewModel {
  _FakeVm() : super(firestore: FakeFirebaseFirestore());

  final calls = <String>[];
  final controllers = <String, StreamController<Map<String, dynamic>>>{};
  final pauses = <String, int>{};
  final resumes = <String, int>{};

  Stream<Map<String, dynamic>> _make(String key) {
    calls.add(key);
    final controller = StreamController<Map<String, dynamic>>(
      onPause: () => pauses[key] = (pauses[key] ?? 0) + 1,
      onResume: () => resumes[key] = (resumes[key] ?? 0) + 1,
    );
    controllers[key] = controller;
    return controller.stream;
  }

  int count(String key) => calls.where((c) => c == key).length;

  @override
  Stream<Map<String, dynamic>> getDailyReport(DateTime selectedDate) =>
      _make('daily');

  @override
  Stream<Map<String, dynamic>> getWeeklyReport(DateTime weekStart) =>
      _make('weekly');

  @override
  Stream<Map<String, dynamic>> getMonthlyReport(DateTime selectedMonth) =>
      _make('monthly');
}

Future<void> _telefono375(WidgetTester tester) async {
  tester.view.physicalSize = const Size(375 * 3, 812 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

Widget _app(AdminReportesViewModel vm) =>
    MaterialApp(home: AdminReportesPage(viewModel: vm));

/// Deja correr el tiempo (el VM consulta cada 2 s) y las consultas async.
Future<void> _avanzar(WidgetTester tester, {int segundos = 6}) async {
  for (var i = 0; i < segundos * 2; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

String _kpi(WidgetTester tester, String etiqueta) {
  final card = find
      .ancestor(of: find.text(etiqueta), matching: find.byType(DashKpiCard))
      .first;
  final rich = tester
      .widgetList<Text>(find.descendant(of: card, matching: find.byType(Text)))
      .firstWhere((t) => t.textSpan != null);
  return rich.textSpan!.toPlainText();
}

void _sinErrores(WidgetTester tester) {
  final error = tester.takeException();
  if (error is FlutterError) fail(error.toStringDeep());
  expect(error, isNull);
}

Future<void> _sembrar(FakeFirebaseFirestore db) async {
  final now = DateTime.now();
  final hoy = DateTime(now.year, now.month, now.day);
  final lunes = weekStartOf(hoy);
  Timestamp ts(DateTime d) => Timestamp.fromDate(d);

  await db.collection('class_schedules').doc('s1').set({
    'time': '07:00',
    'capacity': 30,
    'daysOfWeek': [1, 2, 3, 4, 5, 6, 7],
    'active': true,
  });
  await db.collection('users').doc('u1').set({
    'membershipStatus': 'active',
    'createdAt': ts(hoy.add(const Duration(minutes: 1))),
  });
  await db.collection('users').doc('u2').set({'membershipStatus': 'expired'});

  Future<void> booking(DateTime classDate, String status) =>
      db.collection('bookings').add({
        'userId': 'u1',
        'scheduleId': 's1',
        'scheduleTime': '07:00',
        'status': status,
        'classDate': ts(classDate),
        'createdAt': ts(classDate),
      });

  await booking(hoy, 'attended');
  await booking(hoy, 'attended');
  await booking(hoy, 'confirmed');
  // Reserva del lunes de esta semana a medianoche: antes quedaba fuera de la
  // consulta semanal porque el inicio de semana arrastraba la hora actual.
  await booking(lunes, 'attended');

  Future<void> payment(String type, num amount) =>
      db.collection('payments').add({
        'userId': 'u1',
        'type': type,
        'amount': amount,
        'status': 'approved',
        'paymentDate': ts(hoy),
        'createdAt': ts(hoy.add(const Duration(minutes: 1))),
      });
  await payment('monthly', 25000);
  await payment('enrollment', 5000);
}

void main() {
  group('Página (VM simulado)', () {
    testWidgets('encabezado, selector segmentado y sin botón de refrescar', (
      tester,
    ) async {
      await _telefono375(tester);
      final vm = _FakeVm();
      await tester.pumpWidget(_app(vm));
      await tester.pump();

      expect(find.text('REPORTES'), findsOneWidget);
      expect(find.text('Analítica del gimnasio'), findsOneWidget);
      expect(find.byType(DashSegmented), findsOneWidget);
      expect(find.text('DIARIO'), findsOneWidget);
      expect(find.text('SEMANAL'), findsOneWidget);
      expect(find.text('MENSUAL'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      expect(find.byIcon(Icons.refresh_rounded), findsNothing);
      expect(find.byType(DashRoundButton), findsNothing);
      _sinErrores(tester);
    });

    testWidgets('cada pestaña se carga recién al visitarla', (tester) async {
      await _telefono375(tester);
      final vm = _FakeVm();
      await tester.pumpWidget(_app(vm));
      await tester.pump();
      expect(vm.calls, ['daily']);

      await tester.tap(find.text('SEMANAL'));
      await tester.pump();
      expect(vm.calls, ['daily', 'weekly']);

      await tester.tap(find.text('MENSUAL'));
      await tester.pump();
      expect(vm.calls, ['daily', 'weekly', 'monthly']);
      _sinErrores(tester);
    });

    testWidgets(
      'cambiar de pestaña conserva período y datos, pausa la oculta y no recarga',
      (tester) async {
        await _telefono375(tester);
        final vm = _FakeVm();
        await tester.pumpWidget(_app(vm));
        await tester.pump();

        vm.controllers['daily']!.add({
          'totalAsistencias': 7,
          'clasesCompletadas': 1,
          'clasesTotales': 2,
          'alumnosNuevos': 0,
          'pagosRecibidos': 0,
          'tasaAsistencia': 10,
          'clases': [
            {'hora': '07:00', 'inscritos': 3, 'capacidad': 30},
          ],
        });
        await tester.pump();
        expect(find.text('07:00'), findsOneWidget);

        // Cambia de día en Diario.
        await tester.tap(find.byTooltip('Día anterior'));
        await tester.pump();
        final ayer = dailyTitle(addDays(DateTime.now(), -1)).toUpperCase();
        expect(find.text(ayer), findsOneWidget);
        expect(vm.count('daily'), 2);
        vm.controllers['daily']!.add({'clases': []});
        await tester.pump();
        expect(find.text('Sin clases con reservas'), findsOneWidget);

        // Va a Semanal y a Mensual y vuelve a Diario.
        await tester.tap(find.text('SEMANAL'));
        await tester.pump();
        expect(vm.pauses['daily'], 1);
        await tester.tap(find.text('MENSUAL'));
        await tester.pump();
        await tester.tap(find.text('DIARIO'));
        await tester.pump();

        expect(vm.resumes['daily'], 1);
        expect(vm.pauses['weekly'], 1);
        expect(vm.pauses['monthly'], 1);
        // Mismo día elegido, mismo dato y ningún reporte vuelto a pedir.
        expect(find.text(ayer), findsOneWidget);
        expect(find.text('Sin clases con reservas'), findsOneWidget);
        expect(vm.count('daily'), 2);
        expect(vm.count('weekly'), 1);
        expect(vm.count('monthly'), 1);
        _sinErrores(tester);
      },
    );

    testWidgets('al salir de la página se cancelan las suscripciones', (
      tester,
    ) async {
      await _telefono375(tester);
      final vm = _FakeVm();
      await tester.pumpWidget(_app(vm));
      await tester.pump();
      expect(vm.controllers['daily']!.hasListener, isTrue);

      await tester.pumpWidget(const SizedBox());
      expect(vm.controllers['daily']!.hasListener, isFalse);
    });
  });

  group('Página con el VM real sobre Firestore simulado', () {
    testWidgets(
      'REGRESIÓN: Mensual sin pagos (como en producción, fase de acceso '
      'libre) no se ve como recuadro gris',
      (tester) async {
        await _telefono375(tester);
        final db = FakeFirebaseFirestore(); // sin pagos ni nada
        await tester.pumpWidget(_app(AdminReportesViewModel(firestore: db)));
        await tester.pump();

        await tester.tap(find.text('MENSUAL'));
        await _avanzar(tester);

        // Antes: UnsupportedError "Infinity or NaN toInt" dentro del builder
        // del StreamBuilder (0 / 0 en el desglose de ingresos).
        _sinErrores(tester);
        expect(
          find.text('Sin pagos aprobados en este período.'),
          findsOneWidget,
        );
        expect(find.text('DESGLOSE DE INGRESOS'), findsOneWidget);
        expect(_kpi(tester, 'INGRESOS'), r'$0');

        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets('Diario y Semanal también cargan con Firestore vacío', (
      tester,
    ) async {
      await _telefono375(tester);
      final db = FakeFirebaseFirestore();
      await tester.pumpWidget(_app(AdminReportesViewModel(firestore: db)));
      await tester.pump();

      await _avanzar(tester);
      expect(find.text('Sin clases con reservas'), findsOneWidget);
      _sinErrores(tester);

      await tester.tap(find.text('SEMANAL'));
      await _avanzar(tester);
      expect(find.text('—'), findsNWidgets(2));
      expect(find.text('N/A'), findsNothing);
      for (var i = 0; i < 7; i++) {
        expect(find.byKey(ValueKey('adminReportesBar$i')), findsOneWidget);
      }
      _sinErrores(tester);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('con datos: cifras de las tres pestañas', (tester) async {
      await _telefono375(tester);
      final db = FakeFirebaseFirestore();
      await _sembrar(db);
      await tester.pumpWidget(_app(AdminReportesViewModel(firestore: db)));
      await tester.pump();

      // Diario: una clase de las 07:00 con las reservas de hoy y $30K.
      await _avanzar(tester);
      expect(find.text('07:00'), findsOneWidget);
      expect(_kpi(tester, 'INGRESOS'), r'$30K');
      _sinErrores(tester);

      // Semanal: 2 asistencias de hoy + 1 del lunes a medianoche = 3.
      await tester.tap(find.text('SEMANAL'));
      await _avanzar(tester);
      expect(_kpi(tester, 'ASISTENCIAS'), '3');
      expect(_kpi(tester, 'ALUMNOS ACTIVOS'), '1');
      expect(_kpi(tester, 'INGRESOS'), r'$30K');
      _sinErrores(tester);

      // Mensual: ingresos con desglose, retención 1 activo / 1 baja = 50 %.
      await tester.tap(find.text('MENSUAL'));
      await _avanzar(tester);
      expect(find.text(r'$30.000'), findsOneWidget);
      expect(_kpi(tester, 'INGRESOS'), r'$30K');
      expect(_kpi(tester, 'RETENCIÓN'), '50%');
      expect(find.text('Sin pagos aprobados en este período.'), findsNothing);
      _sinErrores(tester);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
