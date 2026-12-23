import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_registrar_pago.dart';
import 'package:ayutthaya_camp/features/payments/models/payment.dart';
import 'package:ayutthaya_camp/features/plans/models/plan.dart';

import 'pagos_test_fonts.dart';

final _ahora = DateTime(2026, 12, 22, 20);

Plan _plan(String id, String name, double price, int? clases) => Plan(
  id: id,
  name: name,
  price: price,
  durationDays: 30,
  description: '',
  classesPerMonth: clases,
  createdAt: DateTime(2026),
);

final _planes = [
  _plan('guerrero', 'Plan Guerrero', 45000, 8),
  _plan('peleador', 'Plan Peleador', 65000, null),
];

void _pantalla(WidgetTester tester, [Size size = const Size(375, 1400)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<List<PagoRecibido>> _abrir(
  WidgetTester tester, {
  MembresiaAlumno membresia = const MembresiaAlumno(estado: 'active'),
  Object? falla,
  Completer<void>? espera,
  Size size = const Size(375, 1400),
}) async {
  _pantalla(tester, size);
  final registrados = <PagoRecibido>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showDashSheet<bool>(
              context,
              builder: (_) => AdminRegistrarPagoSheet(
                alumno: 'Valentina Soto',
                membresia: membresia,
                planes: Stream.value(_planes),
                precioMatricula: () async => 10000,
                ahora: _ahora,
                onRegistrar: (pago) async {
                  registrados.add(pago);
                  await espera?.future;
                  if (falla != null) throw falla;
                },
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
  return registrados;
}

Finder get _boton => find.descendant(
  of: find.byType(DashButton),
  matching: find.text('REGISTRAR PAGO'),
);

Future<void> _tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('plan y medio: muestra total y vencimiento, y registra', (
    tester,
  ) async {
    final registrados = await _abrir(tester);
    await _tocar(tester, find.text('PLAN GUERRERO'));
    expect(find.text(r'$45.000'), findsNWidgets(2));
    expect(find.text('Queda activo hasta el 21 de enero de 2027.'), findsOne);

    await _tocar(tester, find.text('Efectivo'));
    await _tocar(tester, _boton);
    final pago = registrados.single;
    expect(pago.plan.id, 'guerrero');
    expect(pago.medio, PaymentMethod.cash);
    expect(pago.conMatricula, isFalse);
    expect(find.byType(AdminRegistrarPagoSheet), findsNothing);
  });

  testWidgets('sin plan o sin medio no registra y dice qué falta', (
    tester,
  ) async {
    final registrados = await _abrir(tester);
    await _tocar(tester, _boton);
    expect(find.text('Elige el plan que pagó.'), findsOne);
    await _tocar(tester, find.text('PLAN PELEADOR'));
    await _tocar(tester, _boton);
    expect(find.text('Elige cómo te pagó.'), findsOne);
    expect(registrados, isEmpty);
  });

  testWidgets('la matrícula se suma al total', (tester) async {
    final registrados = await _abrir(
      tester,
      membresia: const MembresiaAlumno(estado: 'none'),
    );
    await _tocar(tester, find.text('PLAN PELEADOR'));
    await _tocar(tester, find.byType(Switch));
    expect(find.text(r'$75.000'), findsOne);
    await _tocar(tester, find.text('Tarjeta'));
    await _tocar(tester, _boton);
    expect(registrados.single.conMatricula, isTrue);
    expect(registrados.single.medio, PaymentMethod.pos);
  });

  testWidgets('si renueva antes, los días que quedan se suman', (tester) async {
    await _abrir(
      tester,
      membresia: MembresiaAlumno(
        estado: 'active',
        plan: 'Plan Guerrero',
        vence: DateTime(2026, 12, 28, 23, 59),
      ),
    );
    await _tocar(tester, find.text('PLAN GUERRERO'));
    expect(find.text('Queda activo hasta el 27 de enero de 2027.'), findsOne);
  });

  testWidgets('si falla sigue abierta con el motivo', (tester) async {
    await _abrir(tester, falla: Exception('Tiene un pago por revisar.'));
    await _tocar(tester, find.text('PLAN GUERRERO'));
    await _tocar(tester, find.text('Efectivo'));
    await _tocar(tester, _boton);
    expect(find.text('Tiene un pago por revisar.'), findsOne);
    expect(find.byType(AdminRegistrarPagoSheet), findsOne);
  });

  testWidgets('tocar dos veces registra una sola', (tester) async {
    final espera = Completer<void>();
    final registrados = await _abrir(tester, espera: espera);
    await _tocar(tester, find.text('PLAN GUERRERO'));
    await _tocar(tester, find.text('Efectivo'));
    await tester.ensureVisible(_boton);
    await tester.pumpAndSettle();
    await tester.tap(_boton);
    await tester.pump();
    await tester.tap(find.byType(CircularProgressIndicator));
    await tester.pump();
    expect(registrados, hasLength(1));
    espera.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('cabe en un teléfono chico', (tester) async {
    await _abrir(tester, size: const Size(320, 568));
    await _tocar(tester, find.text('PLAN GUERRERO'));
    await _tocar(tester, find.byType(Switch));
    expect(tester.takeException(), isNull);
  });

  group('AdminMembresiaCard', () {
    Future<void> montar(WidgetTester tester, MembresiaAlumno m) async {
      _pantalla(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminMembresiaCard(
              membresia: m,
              ahora: _ahora,
              onRegistrarPago: () {},
            ),
          ),
        ),
      );
    }

    testWidgets('cada estado se entiende', (tester) async {
      final casos = {
        const MembresiaAlumno(estado: 'none'): 'SIN MATRÍCULA',
        const MembresiaAlumno(estado: 'active'): 'SIN MENSUALIDAD',
        const MembresiaAlumno(estado: 'pending'): 'EN REVISIÓN',
        MembresiaAlumno(estado: 'active', vence: DateTime(2027)): 'AL DÍA',
        MembresiaAlumno(estado: 'active', vence: DateTime(2026)): 'VENCIDA',
        const MembresiaAlumno(estado: 'inactive'): 'VENCIDA',
      };
      for (final MapEntry(key: m, value: texto) in casos.entries) {
        await montar(tester, m);
        expect(find.text(texto), findsOne, reason: texto);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
