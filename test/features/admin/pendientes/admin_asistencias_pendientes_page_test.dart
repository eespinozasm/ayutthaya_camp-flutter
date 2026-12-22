import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_asistencias_pendientes_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/viewmodels/admin_clases_viewmodel.dart';

import '../perfil/admin_perfil_test_fonts.dart';

/// Escribe en el Firestore falso el mismo estado que el ViewModel real, que
/// no se puede instanciar sin Firebase.
class _FakeViewModel extends Fake implements AdminClasesViewModel {
  final FakeFirebaseFirestore db;
  final llamadas = <String>[];
  Object? falla;
  Completer<void>? espera;

  _FakeViewModel(this.db);

  Future<void> _decidir(String id, String status) async {
    llamadas.add('$status:$id');
    await espera?.future;
    if (falla != null) throw falla!;
    await db.collection('bookings').doc(id).update({'status': status});
  }

  @override
  Future<void> approveAttendance(String bookingId) =>
      _decidir(bookingId, 'attended');

  @override
  Future<void> rejectAttendance(String bookingId) =>
      _decidir(bookingId, 'rejected');
}

void main() {
  late FakeFirebaseFirestore db;
  late _FakeViewModel vm;

  setUpAll(cargarFuentesReales);

  setUp(() {
    db = FakeFirebaseFirestore();
    vm = _FakeViewModel(db);
  });

  Future<void> reserva(
    String id,
    String alumno, {
    required DateTime clase,
    String hora = '19:00',
    String instructor = 'Felipe Román',
    String status = 'pendingApproval',
  }) => db.collection('bookings').doc(id).set({
    'userId': 'uid-$id',
    'userName': alumno,
    'userEmail': 'a@test.cl',
    'scheduleId': 's1',
    'scheduleTime': hora,
    'scheduleType': 'Muay Thai',
    'instructor': instructor,
    'classDate': Timestamp.fromDate(clase),
    'status': status,
    'createdAt': Timestamp.fromDate(clase),
  });

  Future<void> abrir(
    WidgetTester tester, {
    String? soloInstructor,
    double ancho = 375,
  }) async {
    tester.view.physicalSize = Size(ancho, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAsistenciasPendientesPage(
          firestore: db,
          viewModel: vm,
          soloInstructor: soloInstructor,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('muestra las pendientes de cualquier fecha y solo esas', (
    tester,
  ) async {
    await reserva('b1', 'Diego Merino', clase: DateTime(2025, 7, 24));
    await reserva('b2', 'Alba Ñungo', clase: DateTime(2025, 11, 30));
    await reserva(
      'b3',
      'Ya Aprobado',
      clase: DateTime(2025, 11, 30),
      status: 'attended',
    );
    await abrir(tester);

    expect(find.text('Ya Aprobado'), findsNothing);
    // La más reciente arriba, con el día de la clase como título.
    expect(find.text('DOMINGO 30 DE NOVIEMBRE'), findsOneWidget);
    expect(find.text('JUEVES 24 DE JULIO'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Alba Ñungo')).dy,
      lessThan(tester.getTopLeft(find.text('Diego Merino')).dy),
    );
  });

  testWidgets('aprobar guarda la decisión y saca la fila', (tester) async {
    await reserva('b1', 'Diego Merino', clase: DateTime(2025, 11, 30));
    await abrir(tester);

    await tester.tap(find.text('APROBAR'));
    await tester.pumpAndSettle();

    expect(vm.llamadas, ['attended:b1']);
    expect(find.text('Asistencia de Diego Merino aprobada'), findsOneWidget);
    expect(find.text('TODO AL DÍA'), findsOneWidget);
  });

  testWidgets('rechazar guarda la decisión y deja las demás', (tester) async {
    await reserva('b1', 'Diego Merino', clase: DateTime(2025, 11, 30));
    await reserva('b2', 'Alba Ñungo', clase: DateTime(2025, 11, 27));
    await abrir(tester);

    await tester.tap(find.text('RECHAZAR').first);
    await tester.pumpAndSettle();

    expect(vm.llamadas, ['rejected:b1']);
    expect(find.text('Diego Merino'), findsNothing);
    expect(find.text('Alba Ñungo'), findsOneWidget);
  });

  testWidgets('mientras guarda no acepta otro toque', (tester) async {
    await reserva('b1', 'Diego Merino', clase: DateTime(2025, 11, 30));
    await abrir(tester);
    vm.espera = Completer<void>();

    await tester.tap(find.text('APROBAR'));
    await tester.pump();
    await tester.tap(find.text('RECHAZAR'));
    await tester.pump();
    expect(vm.llamadas, ['attended:b1']);

    vm.espera!.complete();
    await tester.pumpAndSettle();
    expect(find.text('TODO AL DÍA'), findsOneWidget);
  });

  testWidgets('si falla avisa y la fila sigue disponible', (tester) async {
    await reserva('b1', 'Diego Merino', clase: DateTime(2025, 11, 30));
    await abrir(tester);
    vm.falla = Exception('sin red');

    await tester.tap(find.text('APROBAR'));
    await tester.pumpAndSettle();

    expect(
      find.text('No se pudo guardar. Inténtalo de nuevo.'),
      findsOneWidget,
    );
    expect(find.text('APROBAR'), findsOneWidget);
  });

  testWidgets('con instructor propio solo muestra sus clases', (tester) async {
    await reserva('b1', 'Diego Merino', clase: DateTime(2025, 11, 30));
    await reserva(
      'b2',
      'Alba Ñungo',
      clase: DateTime(2025, 11, 30),
      instructor: 'Francisco Poveda',
    );
    await abrir(tester, soloInstructor: 'Felipe Román');

    expect(find.text('Diego Merino'), findsOneWidget);
    expect(find.text('Alba Ñungo'), findsNothing);
  });

  testWidgets('sin desbordes a 320 pt con nombres largos', (tester) async {
    await reserva(
      'b1',
      'Maximiliano Alejandro Fernández de la Cruz',
      clase: DateTime(2025, 11, 30),
      instructor: 'Francisco Javier Poveda Santander',
    );
    await abrir(tester, ancho: 320);
    expect(tester.takeException(), isNull);
  });
}
