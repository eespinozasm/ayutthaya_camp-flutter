import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/growth/presentation/viewmodels/growth_viewmodel.dart';

Future<void> seedBooking(
  FakeFirebaseFirestore fake, {
  required String userId,
  required DateTime classDate,
  String status = 'attended',
}) {
  return fake.collection('bookings').add({
    'userId': userId,
    'status': status,
    'classDate': Timestamp.fromDate(classDate),
  }).then((_) {});
}

void main() {
  late FakeFirebaseFirestore fake;
  late GrowthViewModel vm;

  setUp(() {
    fake = FakeFirebaseFirestore();
    vm = GrowthViewModel(firestore: fake);
  });

  test('usuario sin clases: rango inicial, racha 0, sin rank-up', () async {
    await fake.collection('users').doc('u1').set({'email': 'a@b.c'});

    await vm.cargar('u1');

    expect(vm.loading, isFalse);
    expect(vm.error, isNull);
    expect(vm.clasesTotales, 0);
    expect(vm.rango.nombre, 'Nak Rian IV');
    expect(vm.rachaSemanas, 0);
    expect(vm.misiones.length, 3);
    expect(vm.rankUpPendiente, isNull);
  });

  test('solo cuentan los bookings attended', () async {
    await fake.collection('users').doc('u1').set({'lastSeenRankIndex': 0});
    await seedBooking(fake, userId: 'u1', classDate: DateTime(2026, 12, 15));
    await seedBooking(
      fake,
      userId: 'u1',
      classDate: DateTime(2026, 12, 14),
      status: 'noShow',
    );
    await seedBooking(
      fake,
      userId: 'u1',
      classDate: DateTime(2026, 12, 14),
      status: 'confirmed',
    );
    await seedBooking(fake, userId: 'u2', classDate: DateTime(2026, 12, 15));

    await vm.cargar('u1');

    expect(vm.clasesTotales, 1);
  });

  test('deriva rango, progreso y misiones de las clases', () async {
    await fake.collection('users').doc('u1').set({'lastSeenRankIndex': 1});
    for (var i = 0; i < 9; i++) {
      await seedBooking(
        fake,
        userId: 'u1',
        classDate: DateTime(2026, 10, 1).add(Duration(days: i * 7)),
      );
    }

    await vm.cargar('u1');

    expect(vm.clasesTotales, 9);
    expect(vm.rango.nombre, 'Nak Rian III'); // 9 ~/ 8 = 1
    expect(vm.progresoEnDivision, 1);
    expect(vm.clasesParaSiguiente, 7);
    expect(vm.misionesHistoricas, 9); // 9 semanas × 1 clase
  });

  test('rank-up pendiente cuando el rango supera lastSeenRankIndex', () async {
    await fake.collection('users').doc('u1').set({'lastSeenRankIndex': 0});
    for (var i = 0; i < 8; i++) {
      await seedBooking(
        fake,
        userId: 'u1',
        classDate: DateTime(2026, 12, 1).add(Duration(days: i)),
      );
    }

    await vm.cargar('u1');

    expect(vm.rango.index, 1);
    expect(vm.rankUpPendiente?.nombre, 'Nak Rian III');

    await vm.confirmarRankUpVisto();

    expect(vm.rankUpPendiente, isNull);
    final doc = await fake.collection('users').doc('u1').get();
    expect(doc.data()?['lastSeenRankIndex'], 1);
  });

  test('sin lastSeenRankIndex y con clases: debut con el rango actual', () async {
    await fake.collection('users').doc('u1').set({'email': 'a@b.c'});
    await seedBooking(fake, userId: 'u1', classDate: DateTime(2026, 12, 15));

    await vm.cargar('u1');

    expect(vm.rankUpPendiente?.index, 0); // Nak Rian IV, se muestra una vez
  });

  test('rango ya visto: no hay rank-up', () async {
    await fake.collection('users').doc('u1').set({'lastSeenRankIndex': 5});
    await seedBooking(fake, userId: 'u1', classDate: DateTime(2026, 12, 15));

    await vm.cargar('u1');

    expect(vm.rankUpPendiente, isNull);
  });
}
