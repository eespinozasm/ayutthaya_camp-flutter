import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/config/app_constants.dart';
import 'package:ayutthaya_camp/core/config/feature_flags.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/bookings/services/booking_service.dart';
import 'package:ayutthaya_camp/features/payments/membership.dart';
import 'package:ayutthaya_camp/features/payments/models/payment.dart';
import 'package:ayutthaya_camp/features/payments/services/payment_service.dart';
import 'package:ayutthaya_camp/features/plans/services/plan_service.dart';

void main() {
  final ahora = DateTime(2026, 12, 22, 20);

  group('membresía', () {
    test('activa, vencida y acceso libre', () {
      final ayer = DateTime(2026, 12, 21, 23, 59);
      final hoy = DateTime(2026, 12, 22, 23, 59);
      expect(membresiaActiva('active', null, ahora), isTrue);
      expect(membresiaActiva('active', hoy, ahora), isTrue);
      expect(membresiaActiva('active', ayer, ahora), isFalse);
      expect(membresiaActiva('pending', hoy, ahora), isFalse);

      expect(membresiaVencida('active', ayer, ahora), isTrue);
      expect(membresiaVencida('inactive', null, ahora), isTrue);
      expect(membresiaVencida('active', null, ahora), isFalse);
      expect(membresiaVencida('none', null, ahora), isFalse);
    });

    test('vencimientoAlPagar calza con el servidor', () {
      DateTime calcular(String estado, DateTime? vence) => vencimientoAlPagar(
        status: estado,
        vence: vence,
        ahora: ahora,
        dias: 30,
      );
      final desdeHoy = DateTime(2027, 1, 21, 23, 59);
      expect(calcular('none', null), desdeHoy);
      expect(calcular('active', null), desdeHoy);
      expect(calcular('active', DateTime(2026, 12, 1)), desdeHoy);
      expect(
        calcular('active', DateTime(2026, 12, 28, 23, 59)),
        DateTime(2027, 1, 27, 23, 59),
      );
    });
  });

  group('PaymentService', () {
    late FakeFirebaseFirestore db;
    late List<(String, Map<String, dynamic>)> llamadas;
    late PaymentService service;

    setUp(() {
      db = FakeFirebaseFirestore();
      llamadas = [];
      service = PaymentService(
        firestore: db,
        llamar: (nombre, datos) async {
          llamadas.add((nombre, datos));
          return {};
        },
      );
    });

    test('efectivo: no sube nada y manda plan y medio', () async {
      await service.createPayment(
        userId: 'u1',
        type: PaymentType.enrollment,
        method: PaymentMethod.cash,
        planId: 'guerrero',
        paymentDate: ahora,
      );
      final (nombre, datos) = llamadas.single;
      expect(nombre, 'requestPayment');
      expect(datos['method'], 'cash');
      expect(datos['planId'], 'guerrero');
      expect(datos['enrollment'], true);
      expect(datos['receiptUrl'], '');
    });

    test('transferencia sin comprobante no llega al servidor', () async {
      await expectLater(
        service.createPayment(
          userId: 'u1',
          type: PaymentType.monthly,
          method: PaymentMethod.transfer,
          planId: 'guerrero',
          paymentDate: ahora,
        ),
        throwsException,
      );
      expect(llamadas, isEmpty);
    });

    test('registrar, aprobar, rechazar y anular van al servidor', () async {
      await service.registerPayment(
        requestId: 'r1',
        userId: 'u1',
        planId: 'p1',
        method: PaymentMethod.pos,
        conMatricula: false,
      );
      await service.approvePayment('a');
      await service.rejectPayment('b', 'ilegible');
      await service.voidPayment('c', 'error');
      expect(llamadas.map((l) => l.$1), [
        'registerPayment',
        'reviewPayment',
        'reviewPayment',
        'voidPayment',
      ]);
      expect(llamadas[0].$2['method'], 'pos');
      expect(llamadas[0].$2['requestId'], 'r1');
      expect(llamadas[1].$2, {'paymentId': 'a', 'approve': true});
      expect(llamadas[2].$2['reason'], 'ilegible');
      expect((await db.collection('payments').get()).docs, isEmpty);
    });

    test('nuevoId cumple el formato que pide el servidor', () {
      expect(service.nuevoId(), matches(RegExp(r'^[A-Za-z0-9]{16,40}$')));
    });

    test('lee medio, quién aprobó y anulación', () async {
      Future<void> pago(String id, Map<String, Object?> extra) =>
          db.collection('payments').doc(id).set({
            'userId': 'u1',
            'type': 'monthly',
            'amount': 45000,
            'plan': 'Plan Guerrero',
            'paymentDate': Timestamp.fromDate(ahora),
            'createdAt': Timestamp.fromDate(ahora),
            ...extra,
          });
      await pago('v', {
        'status': 'voided',
        'method': 'cash',
        'voidReason': 'Error',
        'voidedByName': 'Francisco',
      });
      await pago('viejo', {'status': 'rejected', 'receiptUrl': 'x'});
      await pago('otro', {'status': 'approved'});

      final lista = await service.getPaymentsByStatus([
        PaymentStatus.rejected,
        PaymentStatus.voided,
      ]).first;
      expect(lista.map((p) => p.id).toSet(), {'v', 'viejo'});
      final v = lista.firstWhere((p) => p.id == 'v');
      expect(v.method, PaymentMethod.cash);
      expect(v.tieneComprobante, isFalse);
      expect(v.voidedByName, 'Francisco');
      expect(lista.firstWhere((p) => p.id == 'viejo').method, isNull);
    });
  });

  test('los planes salen de la lista que cobra el servidor', () async {
    final db = FakeFirebaseFirestore();
    Future<void> plan(String id, int orden, {bool activo = true}) =>
        db.collection('plans').doc(id).set({
          'name': id,
          'price': 1000 * orden,
          'durationDays': 30,
          'classesPerMonth': orden,
          'active': activo,
          'displayOrder': orden,
        });
    await plan('b', 2);
    await plan('a', 1);
    await plan('z', 3, activo: false);

    final planes = await PlanService(firestore: db).getActivePlans().first;
    expect(planes.map((p) => p.id), ['a', 'b']);
    expect(planes.first.price, 1000);
    expect(planes.first.classesPerMonth, 1);
  });

  group('interruptor de cobros', () {
    tearDown(() => AppFlags.cobrosActivos = false);

    test('apagado por defecto; encendido muestra Pagos', () {
      expect(AppFlags.freeAccessPhase, isTrue);
      expect(FeatureFlags.showPagosTab, isFalse);
      AppFlags.cobrosActivos = true;
      expect(AppFlags.freeAccessPhase, isFalse);
      expect(FeatureFlags.showPagosTab, isTrue);
    });

    Future<Object?> reservar(Map<String, Object?> usuario, {int en = 2}) async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('u1').set({
        'role': 'student',
        ...usuario,
      });
      await db.collection('class_schedules').doc('s1').set({'capacity': 30});
      final dia = DateTime.now().add(Duration(days: en));
      try {
        await BookingService(firestore: db).createBooking(
          Booking(
            userId: 'u1',
            userName: 'Ana',
            userEmail: 'ana@t.cl',
            scheduleId: 's1',
            scheduleTime: '19:00',
            scheduleType: 'Muay Thai',
            instructor: 'Francisco',
            classDate: DateTime(dia.year, dia.month, dia.day),
            createdAt: DateTime.now(),
          ),
        );
        return null;
      } catch (e) {
        return e;
      }
    }

    Timestamp vence(int dias) =>
        Timestamp.fromDate(DateTime.now().add(Duration(days: dias)));

    test('sin cobros cualquiera reserva, aunque tenga un plan usado', () async {
      expect(await reservar({'membershipStatus': 'none'}), isNull);
      expect(
        await reservar({'membershipStatus': 'active', 'classesPerMonth': 0}),
        isNull,
      );
    });

    test('con cobros: pendiente, vencido o sin matrícula no reserva', () async {
      AppFlags.cobrosActivos = true;
      expect(
        '${await reservar({'membershipStatus': 'pending'})}',
        contains('en revisión'),
      );
      expect(
        '${await reservar({'membershipStatus': 'active', 'expirationDate': vence(-1)})}',
        contains('ha vencido'),
      );
      expect(
        '${await reservar({'membershipStatus': 'none'})}',
        contains('matricularte'),
      );
    });

    test('con cobros: al día reserva, pero no más allá del plan', () async {
      AppFlags.cobrosActivos = true;
      final alDia = {'membershipStatus': 'active', 'expirationDate': vence(5)};
      expect(await reservar(alDia), isNull);
      expect(
        '${await reservar(alDia, en: 7)}',
        contains('vence antes de esa clase'),
      );
      // Sin fecha: sigue con acceso libre hasta que registren su pago.
      expect(await reservar({'membershipStatus': 'active'}), isNull);
      expect(
        '${await reservar({'membershipStatus': 'active', 'classesPerMonth': 0})}',
        contains('límite'),
      );
    });
  });
}
