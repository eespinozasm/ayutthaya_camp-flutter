import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/familia/models/hijo.dart';
import 'package:ayutthaya_camp/features/familia/presentation/widgets/mi_familia_section.dart';

void main() {
  final hoy = DateTime(2026, 12, 28, 10);

  Booking reserva(DateTime fecha, BookingStatus status) => Booking(
    userId: 'h1',
    userName: 'Mateo',
    userEmail: '',
    scheduleId: 's',
    scheduleTime: '17:00',
    scheduleType: 'Muay Thai Kids',
    instructor: 'Francisco',
    classDate: fecha,
    status: status,
    createdAt: hoy,
  );

  final hijos = [
    Hijo.fromDoc('h1', {
      'nombre': 'Mateo',
      'apellido': 'Rojas',
      'sex': 'male',
      'membershipStatus': 'active',
      'birthDate': Timestamp.fromDate(DateTime(2018, 3, 14)),
    }),
  ];

  test('resumenDeReservas cuenta el mes, el total y la próxima', () {
    final r = resumenDeReservas([
      reserva(DateTime(2026, 12, 2), BookingStatus.attended),
      reserva(DateTime(2026, 12, 9), BookingStatus.attended),
      reserva(DateTime(2026, 11, 4), BookingStatus.attended),
      reserva(DateTime(2026, 12, 30), BookingStatus.confirmed),
      reserva(DateTime(2026, 12, 16), BookingStatus.cancelled),
    ], hoy);
    expect(r.clasesEsteMes, 3);
    expect(r.clasesEnTotal, 3);
    expect(r.proxima?.classDate, DateTime(2026, 12, 30));
  });

  testWidgets('muestra la tarjeta del hijo y responde a los botones', (
    tester,
  ) async {
    Hijo? agendado;
    Hijo? editado;
    var agregar = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MiFamiliaSection(
              hijos: hijos,
              ahora: () => hoy,
              reservasDe: (_) => Stream.value([
                reserva(DateTime(2026, 12, 2), BookingStatus.attended),
                reserva(DateTime(2026, 12, 30), BookingStatus.confirmed),
              ]),
              onAgendar: (h) => agendado = h,
              onEditar: (h) => editado = h,
              onAgregar: () => agregar++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('MI FAMILIA'), findsOneWidget);
    expect(find.text('1 hijo/a'), findsOneWidget);
    expect(find.text('MATEO ROJAS'), findsOneWidget);
    expect(find.text('8 años · Peleador · Activo'), findsOneWidget);
    expect(find.text('2'), findsOneWidget, reason: 'clases este mes');
    expect(find.text('próxima · 17:00'), findsOneWidget);

    await tester.tap(find.text('AGENDAR'));
    expect(agendado?.id, 'h1');
    await tester.tap(find.byTooltip('Editar'));
    expect(editado?.id, 'h1');
    await tester.tap(find.text('AGREGAR HIJO/A'));
    expect(agregar, 1);
  });
}
