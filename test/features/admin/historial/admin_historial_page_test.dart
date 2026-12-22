import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_alumno_historial_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_historial_widgets.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';

import 'historial_test_fonts.dart';

Future<void> _seed(
  FakeFirebaseFirestore db, {
  required DateTime date,
  required BookingStatus status,
  String time = '19:00',
  String instructor = '',
  String userId = 'u1',
  DateTime? created,
}) {
  return db.collection('bookings').add({
    'userId': userId,
    'userName': 'Nicolás Lizama',
    'userEmail': 'nicolas@example.com',
    'scheduleId': 's1',
    'scheduleTime': time,
    'scheduleType': 'Muay Thai',
    'instructor': instructor,
    'classDate': Timestamp.fromDate(date),
    'status': status.name,
    'createdAt': Timestamp.fromDate(created ?? DateTime(2026, 1, 1)),
  });
}

/// Historial de ejemplo: 2 asistidas (Dic), 1 no asistió, 1 por aprobar,
/// 1 rechazada, 1 cancelada, 1 sin resolver (2020), 1 agendada (2099) y 1
/// asistida en noviembre. Otro alumno no debe aparecer.
Future<FakeFirebaseFirestore> _db() async {
  final db = FakeFirebaseFirestore();
  await _seed(
    db,
    date: DateTime(2099, 1, 5),
    status: BookingStatus.confirmed,
    time: '19:00',
  );
  await _seed(
    db,
    date: DateTime(2026, 12, 18),
    status: BookingStatus.attended,
    time: '18:30',
    instructor: 'Francisco Poveda',
  );
  await _seed(
    db,
    date: DateTime(2026, 12, 16),
    status: BookingStatus.attended,
    time: '07:00',
    instructor: 'Felipe Román',
  );
  await _seed(
    db,
    date: DateTime(2026, 12, 14),
    status: BookingStatus.noShow,
    time: '19:30',
  );
  await _seed(
    db,
    date: DateTime(2026, 12, 11),
    status: BookingStatus.pendingApproval,
    time: '18:30',
  );
  await _seed(
    db,
    date: DateTime(2026, 12, 9),
    status: BookingStatus.rejected,
    time: '18:30',
  );
  await _seed(
    db,
    date: DateTime(2026, 12, 7),
    status: BookingStatus.cancelled,
    time: '18:30',
  );
  await _seed(
    db,
    date: DateTime(2026, 11, 27),
    status: BookingStatus.attended,
    time: '18:30',
  );
  await _seed(
    db,
    date: DateTime(2020, 3, 2),
    status: BookingStatus.confirmed,
    time: '18:30',
  );
  await _seed(
    db,
    date: DateTime(2026, 12, 15),
    status: BookingStatus.attended,
    userId: 'otro',
  );
  return db;
}

Future<void> _pump(
  WidgetTester tester,
  FakeFirebaseFirestore db, {
  String name = 'Nicolás Lizama',
  String email = 'nicolas.lizamacastillo88@gmail.com',
  Size size = const Size(375, 812),
  bool settle = true,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: AdminAlumnoHistorialPage(
        userId: 'u1',
        userName: name,
        userEmail: email,
        firestore: db,
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('muestra nombre, correo, rango y las cuatro cifras', (
    tester,
  ) async {
    await _pump(tester, await _db());

    expect(find.text('NICOLÁS LIZAMA'), findsOneWidget);
    expect(find.text('nicolas.lizamacastillo88@gmail.com'), findsOneWidget);

    // 3 asistidas -> Nak Rian IV, con ilustración del tier.
    expect(find.text('NAK RIAN IV'), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
    expect(find.text('3 clases\nválidas'), findsOneWidget);

    Finder cifra(String key, String texto) => find.descendant(
      of: find.byKey(ValueKey('admin-historial-stat-$key')),
      matching: find.text(texto),
    );
    expect(cifra('total', '9'), findsOneWidget);
    expect(cifra('asistidas', '3'), findsOneWidget);
    // no asistió (1) + rechazada (1)
    expect(cifra('no-asistio', '2'), findsOneWidget);
    expect(cifra('pendientes', '1'), findsOneWidget);
    expect(find.text('Pendiente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la cifra de pendientes solo aparece si hay pendientes', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    await _seed(
      db,
      date: DateTime(2026, 12, 18),
      status: BookingStatus.attended,
    );
    await _pump(tester, db);

    expect(
      find.byKey(const ValueKey('admin-historial-stat-total')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('admin-historial-stat-pendientes')),
      findsNothing,
    );
    expect(find.text('1 clase\nválida'), findsOneWidget);
  });

  testWidgets('agrupa por mes con el más reciente primero', (tester) async {
    // Vista alta: todas las filas quedan construidas y comparables.
    await _pump(tester, await _db(), size: const Size(375, 2600));

    final meses = [
      'ENERO 2099',
      'DICIEMBRE 2026',
      'NOVIEMBRE 2026',
      'MARZO 2020',
    ];
    double? anterior;
    for (final mes in meses) {
      final finder = find.text(mes);
      expect(finder, findsOneWidget, reason: mes);
      final dy = tester.getTopLeft(finder).dy;
      if (anterior != null) expect(dy, greaterThan(anterior), reason: mes);
      anterior = dy;
    }
    expect(find.text('OCTUBRE 2026'), findsNothing);
  });

  testWidgets(
    'cada reserva muestra día, tipo y hora 24 h, instructor y un chip',
    (tester) async {
      await _pump(tester, await _db());

      // Filas visibles al inicio: agendada (2099) y el 18 de dic.
      expect(find.text('Muay Thai · 19:00'), findsOneWidget);
      expect(find.text('Muay Thai · 18:30'), findsWidgets);
      expect(find.text('AGENDADA'), findsOneWidget);

      final fila18 = find.widgetWithText(AdminHistorialRow, 'Francisco Poveda');
      expect(fila18, findsOneWidget);
      expect(
        find.descendant(of: fila18, matching: find.text('18')),
        findsOneWidget,
      );
      // 18/12/2026 es viernes.
      expect(
        find.descendant(of: fila18, matching: find.text('VIE')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fila18, matching: find.text('Muay Thai · 18:30')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fila18, matching: find.byType(AdminToneChip)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fila18, matching: find.text('ASISTIÓ')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('los siete estados tienen su chip', (tester) async {
    await _pump(tester, await _db(), size: const Size(375, 2600));

    for (final etiqueta in [
      'AGENDADA',
      'ASISTIÓ',
      'NO ASISTIÓ',
      'POR APROBAR',
      'RECHAZADA',
      'CANCELADA',
      'SIN RESOLVER',
    ]) {
      expect(find.text(etiqueta), findsWidgets, reason: etiqueta);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin reservas muestra el estado vacío y la tarjeta en cero', (
    tester,
  ) async {
    await _pump(tester, FakeFirebaseFirestore());

    expect(
      find.text('Este alumno aún no tiene reservas registradas'),
      findsOneWidget,
    );
    expect(find.text('NAK RIAN IV'), findsOneWidget);
    expect(find.text('0 clases\nválidas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('muestra la carga mientras llegan los datos', (tester) async {
    await _pump(tester, await _db(), settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('NICOLÁS LIZAMA'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets(
    'un error al leer muestra un mensaje amable sin detalle técnico',
    (tester) async {
      final db = FakeFirebaseFirestore();
      // Sin classDate: Booking.fromFirestore falla y el stream emite un error.
      await db.collection('bookings').add({
        'userId': 'u1',
        'status': 'attended',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      });
      await _pump(tester, db);

      expect(find.text('NO SE PUDO CARGAR'), findsOneWidget);
      expect(find.textContaining('Error al cargar historial'), findsOneWidget);
      expect(find.textContaining('TypeError'), findsNothing);
      expect(find.textContaining('null'), findsNothing);
    },
  );

  testWidgets('el botón atrás vuelve a la pantalla anterior', (tester) async {
    tester.view.physicalSize = const Size(375, 812) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = FakeFirebaseFirestore();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminAlumnoHistorialPage(
                    userId: 'u1',
                    userName: 'Ana',
                    userEmail: 'ana@example.com',
                    firestore: db,
                  ),
                ),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('ANA'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('admin-historial-back')));
    await tester.pumpAndSettle();

    expect(find.text('ANA'), findsNothing);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('nombre y correo largos no desbordan en 320 pt', (tester) async {
    await _pump(
      tester,
      await _db(),
      name: 'Maximiliano Alejandro Fernández de la Fuente Sepúlveda',
      email:
          'maximiliano.fernandez.de.la.fuente.sepulveda@correo-largo.example.com',
      size: const Size(320, 640),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(AdminHistorialRankCard), findsOneWidget);
  });

  testWidgets('en 375 pt no hay desbordes en ningún estado', (tester) async {
    await _pump(tester, await _db());

    // Recorre todo el historial buscando overflows.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
