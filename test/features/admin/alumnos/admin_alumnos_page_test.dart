import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_alumnos_page.dart';

Future<void> _seed(
  FakeFirebaseFirestore db,
  String id, {
  required String name,
  required String email,
  String? status,
  String? role,
  DateTime? created,
  DateTime? expires,
}) {
  return db.collection('users').doc(id).set({
    'name': name,
    'email': email,
    'membershipStatus': ?status,
    'role': ?role,
    if (created != null) 'createdAt': Timestamp.fromDate(created),
    if (expires != null) 'expirationDate': Timestamp.fromDate(expires),
  });
}

/// 2 sin membresía, 1 pendiente, 2 activos, 1 inactivo (+1 admin, excluido).
Future<FakeFirebaseFirestore> _db() async {
  final db = FakeFirebaseFirestore();
  await _seed(
    db,
    'u1',
    name: 'Probe Tester',
    email: 'probe@example.com',
    status: 'none',
    created: DateTime(2026, 11, 10),
  );
  await _seed(
    db,
    'u2',
    name: 'Nicolás Lizama',
    email: 'nicolas.lizama@gmail.com',
    created: DateTime(2026, 10, 30),
  );
  await _seed(
    db,
    'u3',
    name: 'Valentina Soto',
    email: 'valentina.soto@gmail.com',
    status: 'pending',
    created: DateTime(2026, 10, 28),
  );
  await _seed(
    db,
    'u4',
    name: 'Matías Fuentes',
    email: 'mfuentes@outlook.com',
    status: 'active',
    created: DateTime(2026, 9, 1),
    expires: DateTime(2027, 1, 12),
  );
  await _seed(
    db,
    'u5',
    name: 'Camila Rojas',
    email: 'camila.rojas@gmail.com',
    status: 'active',
    created: DateTime(2026, 8, 1),
  );
  await _seed(
    db,
    'u6',
    name: 'Diego Merino',
    email: 'diegomerinos@hotmail.com',
    status: 'expired',
    created: DateTime(2026, 7, 1),
    expires: DateTime(2026, 12, 4),
  );
  await _seed(
    db,
    'adm',
    name: 'Admin Jefe',
    email: 'admin@ayutthaya.com',
    role: 'admin',
    status: 'active',
  );
  return db;
}

Future<void> _pump(
  WidgetTester tester,
  FakeFirebaseFirestore db, {
  VoidCallback? onPagos,
  Size size = const Size(375, 812),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: AdminAlumnosPage(
        firestore: db,
        onNavigateToPagos: onPagos ?? () {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _filterChip(String name) =>
    find.byKey(ValueKey('admin-alumnos-filter-$name'));

/// Los chips se desplazan en horizontal: hay que traerlos a la vista antes
/// de tocarlos (en 375 pt los últimos quedan fuera de pantalla).
Future<void> _selectFilter(WidgetTester tester, String name) async {
  await tester.ensureVisible(_filterChip(name));
  await tester.pumpAndSettle();
  await tester.tap(_filterChip(name));
  await tester.pumpAndSettle();
}

String _countOf(WidgetTester tester, String filterName) {
  final chip = tester.widget<DashFilterChip>(_filterChip(filterName));
  return '${chip.count}';
}

void main() {
  testWidgets('con datos: encabezado, conteos y filas (sin admins)', (
    tester,
  ) async {
    await _pump(tester, await _db());

    expect(find.text('ALUMNOS'), findsOneWidget);
    // 6 alumnos; el admin no cuenta.
    expect(find.text('6 en total'), findsOneWidget);
    expect(find.text('Buscar por nombre o correo'), findsOneWidget);

    expect(_countOf(tester, 'todos'), '6');
    expect(_countOf(tester, 'activos'), '2');
    expect(_countOf(tester, 'sinMembresia'), '2');
    expect(_countOf(tester, 'pendientes'), '1');
    expect(_countOf(tester, 'inactivos'), '1');

    expect(find.text('Probe Tester'), findsOneWidget);
    expect(find.text('Admin Jefe'), findsNothing);

    // Estados y fechas por fila.
    expect(find.text('REGISTRADO'), findsNWidgets(2));
    expect(find.text('10/11/26'), findsOneWidget);
    expect(find.text('ACTIVO'), findsWidgets);
    expect(find.text('Vence 12/01/27'), findsOneWidget);
    expect(find.text('INACTIVO'), findsOneWidget);
    expect(find.text('Venció 04/12/26'), findsOneWidget);
    expect(find.text('PENDIENTE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('los más recientes aparecen primero en Todos', (tester) async {
    await _pump(tester, await _db());

    final first = tester.getTopLeft(find.text('Probe Tester')).dy;
    final second = tester.getTopLeft(find.text('Nicolás Lizama')).dy;
    final third = tester.getTopLeft(find.text('Valentina Soto')).dy;
    expect(first, lessThan(second));
    expect(second, lessThan(third));
  });

  testWidgets('chip de filtro aplicado deja solo ese estado y no cambia los '
      'conteos', (tester) async {
    await _pump(tester, await _db());

    await _selectFilter(tester, 'activos');

    expect(find.text('Matías Fuentes'), findsOneWidget);
    expect(find.text('Camila Rojas'), findsOneWidget);
    expect(find.text('Probe Tester'), findsNothing);
    expect(find.text('Valentina Soto'), findsNothing);
    expect(find.text('Diego Merino'), findsNothing);
    // Sin vencimiento = activo por acceso libre.
    expect(find.text('Sin vencimiento'), findsOneWidget);
    // Los conteos siguen siendo los totales.
    expect(_countOf(tester, 'todos'), '6');
    expect(_countOf(tester, 'activos'), '2');

    await _selectFilter(tester, 'sinMembresia');
    expect(find.text('Probe Tester'), findsOneWidget);
    expect(find.text('Nicolás Lizama'), findsOneWidget);
    expect(find.text('Camila Rojas'), findsNothing);

    await _selectFilter(tester, 'todos');
    expect(find.text('Camila Rojas'), findsOneWidget);
    expect(find.text('Probe Tester'), findsOneWidget);
  });

  testWidgets('el buscador filtra por nombre y por correo sin tildes', (
    tester,
  ) async {
    await _pump(tester, await _db());
    final search = find.byKey(const ValueKey('admin-alumnos-search'));

    await tester.enterText(search, 'nicolas');
    await tester.pumpAndSettle();
    expect(find.text('Nicolás Lizama'), findsOneWidget);
    expect(find.text('Probe Tester'), findsNothing);

    await tester.enterText(search, 'HOTMAIL');
    await tester.pumpAndSettle();
    expect(find.text('Diego Merino'), findsOneWidget);
    expect(find.text('Nicolás Lizama'), findsNothing);
  });

  testWidgets('sin coincidencias muestra "Sin resultados" y se puede limpiar', (
    tester,
  ) async {
    await _pump(tester, await _db());
    final search = find.byKey(const ValueKey('admin-alumnos-search'));

    await tester.enterText(search, 'zzzz');
    await tester.pumpAndSettle();
    expect(find.text('SIN RESULTADOS'), findsOneWidget);
    expect(find.text('Probe Tester'), findsNothing);
    // El buscador y los chips siguen visibles para corregir la búsqueda.
    expect(_filterChip('todos'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('admin-alumnos-search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('SIN RESULTADOS'), findsNothing);
    expect(find.text('Probe Tester'), findsOneWidget);
  });

  testWidgets('filtro combinado con búsqueda sin coincidencias', (
    tester,
  ) async {
    await _pump(tester, await _db());

    await _selectFilter(tester, 'pendientes');
    await tester.enterText(
      find.byKey(const ValueKey('admin-alumnos-search')),
      'diego',
    );
    await tester.pumpAndSettle();
    expect(find.text('SIN RESULTADOS'), findsOneWidget);
  });

  testWidgets('sin alumnos muestra "No hay alumnos" y oculta buscador', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    await _seed(db, 'adm', name: 'Admin', email: 'a@a.com', role: 'admin');
    await _pump(tester, db);

    expect(find.text('NO HAY ALUMNOS'), findsOneWidget);
    expect(find.text('0 en total'), findsOneWidget);
    expect(find.byKey(const ValueKey('admin-alumnos-search')), findsNothing);
  });

  testWidgets('estado de carga muestra el encabezado y un spinner', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: AdminAlumnosPage(
          firestore: await _db(),
          onNavigateToPagos: () {},
        ),
      ),
    );
    // Primer frame: aún no llega el snapshot.
    expect(find.text('ALUMNOS'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('pendiente: "Ver pago" abre el diálogo y navega a Pagos', (
    tester,
  ) async {
    var irAPagos = 0;
    await _pump(tester, await _db(), onPagos: () => irAPagos++);

    final verPago = find.byKey(const ValueKey('admin-alumno-ver-pago-u3'));
    expect(verPago, findsOneWidget);
    // Solo el pendiente tiene la acción.
    expect(find.text('VER PAGO'), findsOneWidget);

    await tester.tap(verPago);
    await tester.pumpAndSettle();
    expect(
      find.text('El usuario Valentina Soto ya ha enviado un pago.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(irAPagos, 0);

    await tester.tap(verPago);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('admin-alumnos-dialog-ir-pagos')),
    );
    await tester.pumpAndSettle();
    expect(irAPagos, 1);
  });

  testWidgets('refrescar muestra spinner y luego el snackbar', (tester) async {
    await _pump(tester, await _db());

    await tester.tap(find.byKey(const ValueKey('admin-alumnos-refresh')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('admin-alumnos-refreshing')),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Lista actualizada'), findsOneWidget);
    expect(find.byKey(const ValueKey('admin-alumnos-refresh')), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('layout robusto en 375 pt con nombres y correos largos', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    await _seed(
      db,
      'l1',
      name: 'Maximiliano Alejandro de los Ángeles Fernández-Villarroel',
      email:
          'maximiliano.alejandro.fernandez.villarroel.largo@dominio-muy-largo.example.com',
      status: 'pending',
      created: DateTime(2026, 11, 10),
    );
    await _seed(
      db,
      'l2',
      name: 'Otra Persona Con Nombre Bastante Largo Tambien',
      email: 'otra.persona.con.correo.larguisimo@dominio-muy-largo.example.com',
      status: 'active',
      created: DateTime(2026, 11, 9),
    );
    await _pump(tester, db, size: const Size(375, 812));

    expect(tester.takeException(), isNull);

    // Los chips se desplazan en horizontal sin desbordar.
    await tester.drag(_filterChip('todos'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('layout robusto en 320 pt', (tester) async {
    await _pump(tester, await _db(), size: const Size(320, 640));
    expect(tester.takeException(), isNull);
  });
}
