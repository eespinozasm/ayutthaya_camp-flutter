import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/features/growth/presentation/widgets/mi_camino_section.dart';
import 'package:ayutthaya_camp/features/growth/presentation/viewmodels/growth_viewmodel.dart';

Widget _app(GrowthViewModel vm) {
  return ChangeNotifierProvider.value(
    value: vm,
    child: const MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: MiCaminoSection(uidOverride: 'u1')),
      ),
    ),
  );
}

void main() {
  late FakeFirebaseFirestore fake;
  late GrowthViewModel vm;

  setUp(() {
    fake = FakeFirebaseFirestore();
    vm = GrowthViewModel(firestore: fake);
  });

  testWidgets('estado vacío: mensaje motivacional y rango inicial', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    // lastSeenRankIndex al día para que no intente abrir el overlay.
    await fake.collection('users').doc('u1').set({'lastSeenRankIndex': 0});
    await vm.cargar('u1');

    await tester.pumpWidget(_app(vm));
    await tester.pump();

    expect(find.text('NAK RIAN IV'), findsOneWidget);
    expect(
      find.text('Tu camino comienza con la primera clase'),
      findsOneWidget,
    );
    expect(find.text('Primer golpe'), findsOneWidget);
  });

  testWidgets('con datos: rango derivado y stats', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await fake.collection('users').doc('u1').set({'lastSeenRankIndex': 1});
    for (var i = 0; i < 9; i++) {
      await fake.collection('bookings').add({
        'userId': 'u1',
        'status': 'attended',
        'classDate': Timestamp.fromDate(
          DateTime(2026, 10, 1).add(Duration(days: i * 7)),
        ),
      });
    }
    await vm.cargar('u1');

    await tester.pumpWidget(_app(vm));
    await tester.pump();

    expect(find.text('NAK RIAN III'), findsOneWidget);
    // 9 clases, una por semana en 9 semanas distintas: clasesTotales y
    // misionesHistoricas coinciden legítimamente en 9 (ambos stat tiles).
    expect(find.text('9'), findsNWidgets(2));
    expect(find.text('Clases totales'), findsOneWidget);
    expect(find.text('Misiones cumplidas'), findsOneWidget);
  });
}
