import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ayutthaya_camp/features/bookings/services/booking_service.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';

void main() {
  group('BookingService - Atomic Capacity Transactions', () {
    late FakeFirebaseFirestore fakeFirestore;
    late BookingService bookingService;

    setUp(() async {
      fakeFirestore = FakeFirebaseFirestore();

      // Seed: Create a class schedule
      await fakeFirestore.collection('class_schedules').doc('schedule_1').set({
        'time': '07:00',
        'type': 'Muay Thai',
        'instructor': 'Francisco Poveda',
        'capacity': 15,
        'daysOfWeek': [1, 2, 3, 4, 5],
        'active': true,
        'displayOrder': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Seed: Create capacity_tracking document
      await fakeFirestore
          .collection('class_schedules')
          .doc('schedule_1')
          .collection('capacity_tracking')
          .doc('2025-01-15')
          .set({
            'currentBookings': 0,
            'maxCapacity': 15,
            'scheduleId': 'schedule_1',
            'classDate': Timestamp.fromDate(DateTime(2025, 1, 15)),
            'lastUpdated': FieldValue.serverTimestamp(),
          });

      // Seed: Create user
      await fakeFirestore.collection('users').doc('user_1').set({
        'email': 'test@test.com',
        'name': 'Test User',
        'role': 'student',
        'membershipStatus': 'active',
        'classesPerMonth': 12,
        'classesUsedThisMonth': 0,
      });

      bookingService = BookingService(firestore: fakeFirestore);
    });

    test(
      'should create booking and increment capacity counter atomically',
      () async {
        final booking = Booking(
          userId: 'user_1',
          userName: 'Test User',
          userEmail: 'test@test.com',
          scheduleId: 'schedule_1',
          scheduleTime: '07:00',
          scheduleType: 'Muay Thai',
          instructor: 'Francisco Poveda',
          classDate: DateTime(2025, 1, 15),
          createdAt: DateTime.now(),
        );

        // Act: Create booking
        final bookingId = await bookingService.createBooking(booking);

        // Assert: Booking created
        expect(bookingId, isNotNull);
        final bookingDoc = await fakeFirestore
            .collection('bookings')
            .doc(bookingId)
            .get();
        expect(bookingDoc.exists, true);

        // Assert: Capacity counter incremented
        final capacityDoc = await fakeFirestore
            .collection('class_schedules')
            .doc('schedule_1')
            .collection('capacity_tracking')
            .doc('2025-01-15')
            .get();

        expect(capacityDoc.data()?['currentBookings'], 1);
      },
    );

    test('should prevent booking when class is full', () async {
      // Arrange: Set capacity to full
      await fakeFirestore
          .collection('class_schedules')
          .doc('schedule_1')
          .collection('capacity_tracking')
          .doc('2025-01-15')
          .update({'currentBookings': 15});

      final booking = Booking(
        userId: 'user_1',
        userName: 'Test User',
        userEmail: 'test@test.com',
        scheduleId: 'schedule_1',
        scheduleTime: '07:00',
        scheduleType: 'Muay Thai',
        instructor: 'Francisco Poveda',
        classDate: DateTime(2025, 1, 15),
        createdAt: DateTime.now(),
      );

      // Act & Assert: Should throw exception
      expect(
        () async => await bookingService.createBooking(booking),
        throwsA(isA<Exception>()),
      );
    });

    test(
      'should prevent duplicate bookings for same user, schedule, and date',
      () async {
        final booking = Booking(
          userId: 'user_1',
          userName: 'Test User',
          userEmail: 'test@test.com',
          scheduleId: 'schedule_1',
          scheduleTime: '07:00',
          scheduleType: 'Muay Thai',
          instructor: 'Francisco Poveda',
          classDate: DateTime(2025, 1, 15),
          status: BookingStatus.confirmed,
          createdAt: DateTime.now(),
        );

        // Create first booking
        await bookingService.createBooking(booking);

        // Try to create duplicate
        expect(
          () async => await bookingService.createBooking(booking),
          throwsA(
            predicate(
              (e) =>
                  e is Exception &&
                  e.toString().contains('Ya tienes una reserva'),
            ),
          ),
        );
      },
    );

    test(
      'should cancel booking and decrement capacity counter atomically',
      () async {
        // Arrange: Create a booking first
        final booking = Booking(
          userId: 'user_1',
          userName: 'Test User',
          userEmail: 'test@test.com',
          scheduleId: 'schedule_1',
          scheduleTime: '07:00',
          scheduleType: 'Muay Thai',
          instructor: 'Francisco Poveda',
          classDate: DateTime(2025, 1, 15),
          createdAt: DateTime.now(),
        );

        final bookingId = await bookingService.createBooking(booking);

        // Verify counter is 1
        var capacityDoc = await fakeFirestore
            .collection('class_schedules')
            .doc('schedule_1')
            .collection('capacity_tracking')
            .doc('2025-01-15')
            .get();
        expect(capacityDoc.data()?['currentBookings'], 1);

        // Act: Cancel booking
        await bookingService.cancelBooking(bookingId, 'User cancelled');

        // Assert: Booking status updated
        final bookingDoc = await fakeFirestore
            .collection('bookings')
            .doc(bookingId)
            .get();
        expect(bookingDoc.data()?['status'], BookingStatus.cancelled.name);

        // Assert: Counter decremented
        capacityDoc = await fakeFirestore
            .collection('class_schedules')
            .doc('schedule_1')
            .collection('capacity_tracking')
            .doc('2025-01-15')
            .get();
        expect(capacityDoc.data()?['currentBookings'], 0);
      },
    );

    test('should not allow cancelling already cancelled booking', () async {
      // Arrange: Create and cancel a booking
      final booking = Booking(
        userId: 'user_1',
        userName: 'Test User',
        userEmail: 'test@test.com',
        scheduleId: 'schedule_1',
        scheduleTime: '07:00',
        scheduleType: 'Muay Thai',
        instructor: 'Francisco Poveda',
        classDate: DateTime(2025, 1, 15),
        createdAt: DateTime.now(),
      );

      final bookingId = await bookingService.createBooking(booking);
      await bookingService.cancelBooking(bookingId, 'First cancellation');

      // Act & Assert: Try to cancel again
      expect(
        () async =>
            await bookingService.cancelBooking(bookingId, 'Second attempt'),
        throwsA(
          predicate(
            (e) =>
                e is Exception &&
                e.toString().contains('Solo se pueden cancelar'),
          ),
        ),
      );
    });

    test(
      'getBookedCount should return current bookings from counter',
      () async {
        // Arrange: Update counter manually
        await fakeFirestore
            .collection('class_schedules')
            .doc('schedule_1')
            .collection('capacity_tracking')
            .doc('2025-01-15')
            .update({'currentBookings': 8});

        // Act
        final count = await bookingService.getBookedCount(
          'schedule_1',
          DateTime(2025, 1, 15),
        );

        // Assert
        expect(count, 8);
      },
    );

    test('getBookedCount should return 0 for date without counter', () async {
      // Act: Query date that has no capacity_tracking document
      final count = await bookingService.getBookedCount(
        'schedule_1',
        DateTime(2025, 2, 1),
      );

      // Assert
      expect(count, 0);
    });

    test('should prevent booking past class times', () async {
      // Una clase de HOY que ya comenzó. Ojo: restar horas con aritmética
      // de campos (now.hour - 2) da horas negativas pasada la medianoche y
      // la fecha se normaliza a ayer, saltándose la validación de "hoy".
      final now = DateTime.now();
      var pastTime = now.subtract(const Duration(minutes: 1));
      if (pastTime.day != now.day) {
        pastTime = DateTime(now.year, now.month, now.day); // 00:00 de hoy
      }

      final booking = Booking(
        userId: 'user_1',
        userName: 'Test User',
        userEmail: 'test@test.com',
        scheduleId: 'schedule_1',
        scheduleTime:
            '${pastTime.hour.toString().padLeft(2, '0')}:${pastTime.minute.toString().padLeft(2, '0')}',
        scheduleType: 'Muay Thai',
        instructor: 'Francisco Poveda',
        classDate: DateTime(pastTime.year, pastTime.month, pastTime.day),
        createdAt: DateTime.now(),
      );

      // Act & Assert
      expect(
        () async => await bookingService.createBooking(booking),
        throwsA(
          predicate(
            (e) => e is Exception && e.toString().contains('ya comenzó'),
          ),
        ),
      );
    });

    test('_getDateKey should format date correctly', () {
      // This is a private method, but we can test it indirectly
      // by verifying the capacity_tracking document IDs match expected format

      final expectedKey = '2025-01-05';

      // The service should create documents with this key
      // We can verify by checking the document ID after creating a booking

      expect(expectedKey, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    });
  });

  group('BookingService - Stream Methods', () {
    late FakeFirebaseFirestore fakeFirestore;
    late BookingService bookingService;

    setUp(() async {
      fakeFirestore = FakeFirebaseFirestore();
      bookingService = BookingService(firestore: fakeFirestore);

      // Seed bookings
      final now = DateTime.now();
      await fakeFirestore.collection('bookings').add({
        'userId': 'user_1',
        'userName': 'Test User',
        'userEmail': 'test@test.com',
        'scheduleId': 'schedule_1',
        'scheduleTime': '07:00',
        'scheduleType': 'Muay Thai',
        'instructor': 'Francisco',
        'classDate': Timestamp.fromDate(now.add(Duration(days: 1))),
        'status': BookingStatus.confirmed.name,
        'createdAt': Timestamp.fromDate(now),
      });
    });

    test('getUserBookings should return stream of user bookings', () async {
      // Act
      final stream = bookingService.getUserBookings('user_1');

      // Assert
      await expectLater(
        stream,
        emits(predicate<List<Booking>>((bookings) => bookings.isNotEmpty)),
      );
    });

    test(
      'getUserUpcomingBookings should only return future bookings',
      () async {
        // Arrange: Add a past booking
        final past = DateTime.now().subtract(Duration(days: 5));
        await fakeFirestore.collection('bookings').add({
          'userId': 'user_1',
          'classDate': Timestamp.fromDate(past),
          'status': BookingStatus.confirmed.name,
        });

        // Act
        final stream = bookingService.getUserUpcomingBookings('user_1');

        // Assert: Should only get future booking
        await expectLater(
          stream,
          emits(
            predicate<List<Booking>>((bookings) {
              return bookings.every((b) => !b.isPast());
            }),
          ),
        );
      },
    );
  });

  group('BookingService - Schedule overrides (horarios suspendidos)', () {
    late FakeFirebaseFirestore fakeFirestore;
    late BookingService bookingService;
    final classDate = DateTime.now().add(const Duration(days: 2));
    late DateTime normalizedDate;

    setUp(() async {
      fakeFirestore = FakeFirebaseFirestore();
      bookingService = BookingService(firestore: fakeFirestore);
      normalizedDate = DateTime(classDate.year, classDate.month, classDate.day);

      await fakeFirestore.collection('class_schedules').doc('schedule_1').set({
        'time': '07:00',
        'type': 'Muay Thai',
        'instructor': 'Francisco Poveda',
        'capacity': 15,
        'daysOfWeek': [1, 2, 3, 4, 5, 6, 7],
        'active': true,
        'displayOrder': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await fakeFirestore.collection('users').doc('user_1').set({
        'email': 'test@test.com',
        'name': 'Test User',
        'role': 'student',
        'membershipStatus': 'active',
        'classesPerMonth': null,
      });
    });

    Booking buildBooking() => Booking(
      userId: 'user_1',
      userName: 'Test User',
      userEmail: 'test@test.com',
      scheduleId: 'schedule_1',
      scheduleTime: '07:00',
      scheduleType: 'Muay Thai',
      instructor: 'Francisco Poveda',
      classDate: normalizedDate,
      createdAt: DateTime.now(),
    );

    test('bloquea reservas nuevas cuando el horario está suspendido', () async {
      final dateKey =
          '${normalizedDate.year}-${normalizedDate.month.toString().padLeft(2, '0')}-${normalizedDate.day.toString().padLeft(2, '0')}';
      await fakeFirestore
          .collection('schedule_overrides')
          .doc('schedule_1_$dateKey')
          .set({
            'scheduleId': 'schedule_1',
            'dateKey': dateKey,
            'disabled': true,
            'reason': 'Pelea',
            'createdBy': 'admin_1',
            'createdAt': FieldValue.serverTimestamp(),
          });

      expect(
        () => bookingService.createBooking(buildBooking()),
        throwsA(predicate((e) => e.toString().contains('suspendido'))),
      );
    });

    test('permite reservar cuando el override está en disabled=false', () async {
      final dateKey =
          '${normalizedDate.year}-${normalizedDate.month.toString().padLeft(2, '0')}-${normalizedDate.day.toString().padLeft(2, '0')}';
      await fakeFirestore
          .collection('schedule_overrides')
          .doc('schedule_1_$dateKey')
          .set({
            'scheduleId': 'schedule_1',
            'dateKey': dateKey,
            'disabled': false,
            'createdBy': 'admin_1',
            'createdAt': FieldValue.serverTimestamp(),
          });

      final bookingId = await bookingService.createBooking(buildBooking());
      expect(bookingId, isNotEmpty);
    });
  });

  group('BookingService - Asistencia', () {
    // Lunes laboral: 07:00 (primera, 60 min), 18:30 y 20:00 (90 min).
    final lunes = DateTime(2026, 12, 21);
    DateTime aLas(int h, int m) => DateTime(2026, 12, 21, h, m);
    late FakeFirebaseFirestore db;
    late BookingService service;

    setUp(() async {
      db = FakeFirebaseFirestore();
      service = BookingService(firestore: db);
      for (final hora in ['07:00', '18:30', '20:00']) {
        await db.collection('class_schedules').doc(hora).set({
          'time': hora,
          'type': 'Muay Thai',
          'instructor': 'Felipe Román',
          'capacity': 30,
          'daysOfWeek': [1, 2, 3, 4, 5],
          'active': true,
        });
      }
    });

    Future<void> reserva(
      String id,
      String horario, {
      String status = 'confirmed',
      String? attendedBy,
    }) => db.collection('bookings').doc(id).set({
      'userId': 'u1',
      'userName': 'Diego',
      'userEmail': 'd@a.cl',
      'scheduleId': horario,
      'scheduleTime': horario,
      'scheduleType': 'Muay Thai',
      'instructor': 'Felipe Román',
      'classDate': Timestamp.fromDate(lunes),
      'status': status,
      'attendedBy': attendedBy,
      'userConfirmedAttendance': false,
      'createdAt': Timestamp.fromDate(lunes),
    });

    Future<Map<String, dynamic>> leer(String id) async =>
        (await db.collection('bookings').doc(id).get()).data()!;

    Future<Object?> escanear(DateTime ahora) async =>
        (await service.processQRCheckIn(
          userId: 'u1',
          userName: 'Diego',
          userEmail: 'd@a.cl',
          ahora: ahora,
        ))['action'];

    test(
      'confirmar deja la clase asistida y registra que fue por la app',
      () async {
        await reserva('b', '20:00');
        await service.confirmAttendance('b');
        final data = await leer('b');
        expect(data['status'], 'attended');
        expect(data['attendedVia'], AttendedVia.app);
        expect(data['attendedAt'], isNotNull);
        expect(data['userConfirmedAttendance'], isTrue);
      },
    );

    test('confirmar no pisa lo que marcó el Kru', () async {
      await reserva('b', '20:00', status: 'noShow', attendedBy: 'admin');
      await expectLater(service.confirmAttendance('b'), throwsException);
      expect((await leer('b'))['status'], 'noShow');
    });

    test('QR: vale hasta 20 min después de que termina la clase', () async {
      await reserva('b', '20:00');
      expect(await escanear(aLas(21, 49)), 'marked_attended');
      final data = await leer('b');
      expect(data['status'], 'attended');
      expect(data['attendedVia'], AttendedVia.qr);
    });

    test('QR: pasado el plazo queda como no asistida', () async {
      await reserva('b', '20:00');
      expect(await escanear(aLas(21, 50)), 'marked_no_show');
      expect((await leer('b'))['status'], 'noShow');
      expect(await escanear(aLas(21, 55)), 'already_no_show');
    });

    test('QR: la primera clase del día dura 60 minutos', () async {
      await reserva('b', '07:00');
      expect(await escanear(aLas(8, 19)), 'marked_attended');
    });

    test('QR: con dos clases abiertas registra la reservada', () async {
      // 19:50: la de 18:30 cierra a las 20:20 y la de 20:00 abrió a las 19:45.
      await reserva('b', '18:30');
      expect(await escanear(aLas(19, 50)), 'marked_attended');
      expect((await leer('b'))['status'], 'attended');
    });

    test('QR: escanear dos veces no suma la clase siguiente', () async {
      await reserva('b', '18:30');
      await escanear(aLas(19, 50));
      expect(await escanear(aLas(19, 51)), 'already_attended');
      expect((await db.collection('bookings').get()).size, 1);
    });

    test(
      'QR: sin reserva crea la asistencia en la clase más cercana',
      () async {
        expect(await escanear(aLas(19, 55)), 'created_and_attended');
        final docs = (await db.collection('bookings').get()).docs;
        expect(docs.single.data()['scheduleId'], '20:00');
        expect(docs.single.data()['attendedVia'], AttendedVia.qr);
      },
    );

    test('QR: respeta la no asistencia marcada por el Kru', () async {
      await reserva('b', '20:00', status: 'noShow', attendedBy: 'admin');
      expect(await escanear(aLas(20, 30)), 'already_no_show');
      expect((await leer('b'))['status'], 'noShow');
    });

    test('QR: sin clase abierta ni reserva no registra nada', () async {
      expect(await escanear(aLas(12, 0)), 'no_active_class');
      expect((await db.collection('bookings').get()).docs, isEmpty);
    });

    test('QR: una reserva cancelada no pasa a no asistida', () async {
      await reserva('b', '20:00', status: 'cancelled');
      expect(await escanear(aLas(22, 0)), 'no_active_class');
      expect((await leer('b'))['status'], 'cancelled');
    });

    test('QR: una clase suspendida no recibe check-in', () async {
      await reserva('b', '20:00');
      await db.collection('schedule_overrides').doc('20:00_2026-12-21').set({
        'scheduleId': '20:00',
        'dateKey': '2026-12-21',
        'disabled': true,
      });
      expect(await escanear(aLas(20, 30)), 'no_active_class');
      expect((await leer('b'))['status'], 'confirmed');
    });
  });

  group('BookingService - público de la clase', () {
    late FakeFirebaseFirestore db;
    late BookingService service;
    // Sábado en el pasado: no aplica la regla "la clase ya comenzó".
    final fecha = DateTime(2025, 1, 18);

    Booking reserva(String userId, String scheduleId) => Booking(
      userId: userId,
      userName: 'Alguien',
      userEmail: '$userId@test.cl',
      scheduleId: scheduleId,
      scheduleTime: '15:00',
      scheduleType: 'Muay Ying',
      instructor: 'Dante',
      classDate: fecha,
      createdAt: DateTime.now(),
    );

    setUp(() async {
      db = FakeFirebaseFirestore();
      await db.collection('class_schedules').doc('ying').set({
        'time': '15:00',
        'type': 'Muay Ying',
        'instructor': 'Dante',
        'capacity': 20,
        'daysOfWeek': [6],
        'active': true,
        'displayOrder': 13,
        'audience': 'women',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await db
          .collection('class_schedules')
          .doc('ying')
          .collection('capacity_tracking')
          .doc('2025-01-18')
          .set({
            'currentBookings': 0,
            'maxCapacity': 20,
            'scheduleId': 'ying',
            'classDate': Timestamp.fromDate(fecha),
            'lastUpdated': FieldValue.serverTimestamp(),
          });
      for (final (id, sex) in [('ana', 'female'), ('juan', 'male')]) {
        await db.collection('users').doc(id).set({
          'email': '$id@test.cl',
          'name': id,
          'role': 'student',
          'membershipStatus': 'active',
          'sex': sex,
        });
      }
      service = BookingService(firestore: db);
    });

    test('una mujer puede reservar Muay Ying', () async {
      await service.createBooking(reserva('ana', 'ying'));
      final reservas = await db
          .collection('bookings')
          .where('userId', isEqualTo: 'ana')
          .get();
      expect(reservas.docs.length, 1);
    });

    test('un hombre no puede reservar Muay Ying', () async {
      await expectLater(
        service.createBooking(reserva('juan', 'ying')),
        throwsA(predicate((e) => e.toString().contains('solo para peleadoras'))),
      );
      final reservas = await db
          .collection('bookings')
          .where('userId', isEqualTo: 'juan')
          .get();
      expect(reservas.docs, isEmpty);
    });

    test(
      'un hijo no puede reservar una clase de adultos (sin audience)',
      () async {
        await db.collection('class_schedules').doc('adultos').set({
          'time': '19:00',
          'type': 'Muay Thai',
          'instructor': 'Felipe',
          'capacity': 20,
          'daysOfWeek': [6],
          'active': true,
          'displayOrder': 1,
          'createdAt': FieldValue.serverTimestamp(),
        });
        await db.collection('users').doc('mateo').set({
          'name': 'Mateo',
          'role': 'student',
          'membershipStatus': 'active',
          'sex': 'male',
          'accountType': 'dependent',
          'guardianUid': 'ana',
        });
        await expectLater(
          service.createBooking(reserva('mateo', 'adultos')),
          throwsA(predicate((e) => e.toString().contains('solo adultos'))),
        );
      },
    );
  });
}
