import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_pagos_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_pagos_logic.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_pagos_source.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_pagos_widgets.dart';
import 'package:ayutthaya_camp/features/payments/models/payment.dart';

import 'pagos_test_fonts.dart';

Payment _pago(
  String id, {
  String name = 'Valentina Soto',
  String email = 'valentina.soto@gmail.com',
  PaymentType type = PaymentType.enrollment,
  double amount = 25000,
  String plan = 'Mensual',
  PaymentStatus status = PaymentStatus.pending,
  DateTime? reviewedAt,
  String? reason,
  String receiptUrl = 'https://example.com/comprobante.jpg',
  PaymentMethod? method,
  String? enrollmentPlan,
  String? reviewedByName,
  String? voidReason,
  DateTime? voidedAt,
  DateTime? periodEnd,
}) {
  return Payment(
    id: id,
    userId: 'u-$id',
    userName: name,
    userEmail: email,
    type: type,
    amount: amount,
    plan: plan,
    paymentDate: DateTime(2026, 12, 21),
    receiptUrl: receiptUrl,
    status: status,
    reviewedAt: reviewedAt,
    rejectionReason: reason,
    method: method,
    enrollmentPlan: enrollmentPlan,
    reviewedByName: reviewedByName,
    voidReason: voidReason,
    voidedAt: voidedAt,
    periodEnd: periodEnd,
    createdAt: DateTime(2026, 12, 21),
  );
}

/// Fuente de datos falsa: cada consulta entrega la lista una vez.
class _FakeSource extends AdminPagosSource {
  final List<Payment> pending;
  final List<Payment> approved;
  final List<Payment> rejected;
  Stream<List<Payment>> Function()? pendingBuilder;

  final aprobadas = <String>[];
  final rechazadas = <(String, String)>[];
  Future<void> Function(String id)? onAprobar;

  _FakeSource({
    this.pending = const [],
    this.approved = const [],
    this.rejected = const [],
    this.pendingBuilder,
  });

  @override
  Stream<List<Payment>> pendientes() =>
      pendingBuilder?.call() ?? Stream.value(pending);

  @override
  Stream<List<Payment>> aprobados() => Stream.value(approved);

  @override
  Stream<List<Payment>> rechazados() => Stream.value(rejected);

  @override
  Future<void> aprobar(String paymentId) async {
    aprobadas.add(paymentId);
    await onAprobar?.call(paymentId);
  }

  @override
  Future<void> rechazar(String paymentId, String motivo) async {
    rechazadas.add((paymentId, motivo));
  }

  final anuladas = <(String, String)>[];
  Object? fallaAlAnular;

  @override
  Future<void> anular(String paymentId, String motivo) async {
    if (fallaAlAnular != null) throw fallaAlAnular!;
    anuladas.add((paymentId, motivo));
  }
}

Future<void> _pump(
  WidgetTester tester,
  _FakeSource source, {
  Size size = const Size(375, 812),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(MaterialApp(home: AdminPagosPage(source: source)));
  await tester.pumpAndSettle();
}

List<Payment> _dosPendientes() => [
  _pago('p1'),
  _pago(
    'p2',
    name: 'Matías Fuentes',
    email: 'mfuentes@outlook.com',
    type: PaymentType.monthly,
    amount: 45000,
    plan: 'Ilimitado',
  ),
];

String _monto(WidgetTester tester, String id) => tester
    .widget<Text>(find.byKey(ValueKey('admin-pagos-monto-$id')))
    .textSpan!
    .toPlainText();

Finder _k(String key) => find.byKey(ValueKey(key));

void main() {
  setUpAll(cargarFuentesReales);

  group('efectivo y anulación', () {
    testWidgets('en efectivo no hay comprobante que ver, solo aprobar', (
      tester,
    ) async {
      final source = _FakeSource(
        pending: [
          _pago(
            'e1',
            plan: 'Matrícula',
            enrollmentPlan: 'Plan Guerrero',
            receiptUrl: '',
            method: PaymentMethod.cash,
          ),
        ],
      );
      await _pump(tester, source);
      expect(find.text('Plan Guerrero · 21 dic · Efectivo'), findsOneWidget);
      expect(_k('admin-pagos-comprobante-e1'), findsNothing);

      await tester.tap(_k('admin-pagos-aprobar-e1'));
      await tester.pumpAndSettle();
      await tester.tap(_k('admin-pagos-aprobar-confirmar'));
      await tester.pumpAndSettle();
      expect(source.aprobadas, ['e1']);
      expect(tester.takeException(), isNull);
    });

    Future<void> anular(WidgetTester tester, _FakeSource source) async {
      await _pump(tester, source);
      await tester.tap(find.text('APROBADOS'));
      await tester.pumpAndSettle();
      expect(find.text('Aprobado: 21 dic 2026 · Francisco'), findsOneWidget);
      await tester.tap(_k('admin-pagos-anular-a1'));
      await tester.pumpAndSettle();
      expect(find.text('ANULAR PAGO'), findsOneWidget);

      // Sin motivo no se anula.
      await tester.tap(_k('admin-pagos-rechazar-confirmar'));
      await tester.pumpAndSettle();
      expect(source.anuladas, isEmpty);

      await tester.enterText(find.byType(TextFormField), 'Plan equivocado');
      await tester.tap(_k('admin-pagos-rechazar-confirmar'));
      await tester.pumpAndSettle();
    }

    _FakeSource conAprobado() => _FakeSource(
      approved: [
        _pago(
          'a1',
          status: PaymentStatus.approved,
          reviewedAt: DateTime(2026, 12, 21),
          reviewedByName: 'Francisco',
          periodEnd: DateTime(2027, 1, 21, 23, 59),
          receiptUrl: '',
          method: PaymentMethod.pos,
        ),
      ],
    );

    testWidgets('anular un aprobado pide el motivo', (tester) async {
      final source = conAprobado();
      await anular(tester, source);
      expect(source.anuladas, [('a1', 'Plan equivocado')]);
    });

    testWidgets('si no se puede anular muestra por qué', (tester) async {
      final source = conAprobado()
        ..fallaAlAnular = Exception('Anula primero ese.');
      await anular(tester, source);
      expect(
        find.text('No se pudo anular: Anula primero ese.'),
        findsOneWidget,
      );
    });

    testWidgets('un aprobado antiguo no ofrece anular', (tester) async {
      await _pump(
        tester,
        _FakeSource(approved: [_pago('v', status: PaymentStatus.approved)]),
      );
      await tester.tap(find.text('APROBADOS'));
      await tester.pumpAndSettle();
      expect(_k('admin-pagos-comprobante-v'), findsOneWidget);
      expect(_k('admin-pagos-anular-v'), findsNothing);
    });

    testWidgets('los anulados aparecen junto a los rechazados', (tester) async {
      await _pump(
        tester,
        _FakeSource(
          rejected: [
            _pago(
              'v1',
              status: PaymentStatus.voided,
              voidReason: 'Plan equivocado',
              voidedAt: DateTime(2026, 12, 22),
            ),
          ],
        ),
      );
      await tester.tap(find.text('RECHAZADOS'));
      await tester.pumpAndSettle();
      expect(find.text('Anulado: 22 dic 2026'), findsOneWidget);
      expect(find.text('Motivo: Plan equivocado'), findsOneWidget);
    });
  });

  group('encabezado y selector', () {
    testWidgets('muestra el título, el subtítulo y el conteo de pendientes', (
      tester,
    ) async {
      await _pump(tester, _FakeSource(pending: _dosPendientes()));

      expect(find.text('PAGOS'), findsOneWidget);
      expect(find.text('Revisión de pagos'), findsOneWidget);
      expect(find.text('PENDIENTES · 2'), findsOneWidget);
      expect(find.text('APROBADOS'), findsOneWidget);
      expect(find.text('RECHAZADOS'), findsOneWidget);
      // Ya no hay AppBar ni TabBar.
      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(TabBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin pendientes el selector no lleva conteo', (tester) async {
      await _pump(tester, _FakeSource());

      expect(find.text('PENDIENTES'), findsOneWidget);
      expect(find.textContaining('·'), findsNothing);
    });

    for (final cantidad in [2, 12, 120]) {
      testWidgets('en 375 pt "Pendientes · $cantidad" cabe en una línea', (
        tester,
      ) async {
        final muchos = [for (var i = 0; i < cantidad; i++) _pago('p$i')];
        await _pump(tester, _FakeSource(pending: muchos));

        final texto = find.text('PENDIENTES · $cantidad');
        expect(texto, findsOneWidget);
        // Una sola línea de 16 px (no se parte en dos).
        expect(tester.getSize(texto).height, lessThan(24));
        // Los tres segmentos siguen visibles dentro de la píldora.
        expect(find.text('APROBADOS'), findsOneWidget);
        expect(find.text('RECHAZADOS'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('el selector cambia de segmento al tocarlo', (tester) async {
      await _pump(tester, _FakeSource(pending: _dosPendientes()));

      final antes = tester
          .widget<AdminPagosSegmented>(find.byType(AdminPagosSegmented))
          .index;
      await tester.tap(find.text('RECHAZADOS'));
      await tester.pumpAndSettle();
      final despues = tester
          .widget<AdminPagosSegmented>(find.byType(AdminPagosSegmented))
          .index;

      expect(antes, 0);
      expect(despues, AdminPagosTab.rechazados.index);
    });
  });

  group('tarjeta de pago pendiente', () {
    testWidgets('monto en grande con miles, tipo, plan y fecha', (
      tester,
    ) async {
      await _pump(tester, _FakeSource(pending: _dosPendientes()));

      expect(find.text('Valentina Soto'), findsOneWidget);
      expect(find.text('valentina.soto@gmail.com'), findsOneWidget);
      expect(find.text('VS'), findsOneWidget);
      expect(find.text('MATRÍCULA'), findsOneWidget);
      expect(find.text('MENSUALIDAD'), findsOneWidget);
      expect(_monto(tester, 'p1'), '\$25.000 CLP');
      expect(_monto(tester, 'p2'), '\$45.000 CLP');
      expect(find.text('Plan Mensual · 21 dic'), findsOneWidget);
      expect(find.text('Plan Ilimitado · 21 dic'), findsOneWidget);
    });

    testWidgets('pendientes ofrecen Comprobante, Aprobar y rechazar', (
      tester,
    ) async {
      await _pump(tester, _FakeSource(pending: [_pago('p1')]));

      expect(_k('admin-pagos-comprobante-p1'), findsOneWidget);
      expect(_k('admin-pagos-aprobar-p1'), findsOneWidget);
      expect(_k('admin-pagos-rechazar-p1'), findsOneWidget);
      expect(find.text('COMPROBANTE'), findsOneWidget);
      expect(find.text('APROBAR'), findsOneWidget);
    });

    testWidgets('el monto grande no se desborda con cifras enormes en 320 pt', (
      tester,
    ) async {
      await _pump(
        tester,
        _FakeSource(
          pending: [
            _pago(
              'p1',
              name: 'Maximiliano Alejandro Fernández de la Fuente Sepúlveda',
              email:
                  'maximiliano.fernandez.de.la.fuente@correo-muy-largo.example.com',
              amount: 12345678,
              plan: 'Ilimitado trimestral con descuento por pronto pago',
            ),
          ],
        ),
        size: const Size(320, 640),
      );

      expect(_monto(tester, 'p1'), '\$12.345.678 CLP');
      expect(tester.takeException(), isNull);
    });

    testWidgets('en 375 pt las tres acciones caben sin desbordar', (
      tester,
    ) async {
      await _pump(tester, _FakeSource(pending: _dosPendientes()));

      for (final id in ['p1', 'p2']) {
        for (final key in ['comprobante', 'aprobar', 'rechazar']) {
          final rect = tester.getRect(_k('admin-pagos-$key-$id'));
          expect(rect.left, greaterThanOrEqualTo(0), reason: key);
          expect(rect.right, lessThanOrEqualTo(375), reason: key);
        }
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('segmentos', () {
    testWidgets('aprobados: fecha de aprobación y solo Comprobante', (
      tester,
    ) async {
      await _pump(
        tester,
        _FakeSource(
          pending: [_pago('p1')],
          approved: [
            _pago(
              'a1',
              status: PaymentStatus.approved,
              type: PaymentType.monthly,
              amount: 45000,
              reviewedAt: DateTime(2026, 12, 22),
            ),
          ],
        ),
      );

      await tester.tap(find.text('APROBADOS'));
      await tester.pumpAndSettle();

      expect(find.text('Aprobado: 22 dic 2026'), findsOneWidget);
      expect(_monto(tester, 'a1'), '\$45.000 CLP');
      expect(_k('admin-pagos-comprobante-a1'), findsOneWidget);
      expect(_k('admin-pagos-aprobar-a1'), findsNothing);
      expect(_k('admin-pagos-rechazar-a1'), findsNothing);
      // La tarjeta pendiente ya no está.
      expect(_k('admin-pagos-card-p1'), findsNothing);
    });

    testWidgets('rechazados: fecha y caja con el motivo', (tester) async {
      await _pump(
        tester,
        _FakeSource(
          rejected: [
            _pago(
              'r1',
              status: PaymentStatus.rejected,
              reviewedAt: DateTime(2026, 12, 23),
              reason: 'Comprobante ilegible',
            ),
            _pago('r2', status: PaymentStatus.rejected),
          ],
        ),
      );

      await tester.tap(find.text('RECHAZADOS'));
      await tester.pumpAndSettle();

      expect(find.text('Rechazado: 23 dic 2026'), findsOneWidget);
      expect(find.text('Motivo: Comprobante ilegible'), findsOneWidget);
      // Sin fecha de revisión ni motivo.
      expect(find.text('Rechazado: -'), findsOneWidget);
      expect(find.textContaining('Motivo:'), findsOneWidget);
      expect(_k('admin-pagos-aprobar-r1'), findsNothing);
      expect(_k('admin-pagos-comprobante-r1'), findsOneWidget);
    });

    testWidgets('cada segmento vacío tiene su mensaje', (tester) async {
      await _pump(tester, _FakeSource());

      expect(find.text('NO HAY PAGOS PENDIENTES'), findsOneWidget);
      await tester.tap(find.text('APROBADOS'));
      await tester.pumpAndSettle();
      expect(find.text('NO HAY PAGOS APROBADOS'), findsOneWidget);
      await tester.tap(find.text('RECHAZADOS'));
      await tester.pumpAndSettle();
      expect(find.text('NO HAY PAGOS RECHAZADOS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('volver a un segmento ya visitado funciona', (tester) async {
      await _pump(tester, _FakeSource(pending: [_pago('p1')]));

      await tester.tap(find.text('APROBADOS'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('PENDIENTES'));
      await tester.pumpAndSettle();

      expect(_k('admin-pagos-card-p1'), findsOneWidget);
    });
  });

  group('carga y error', () {
    testWidgets('muestra la carga mientras llegan los datos', (tester) async {
      final nunca = StreamController<List<Payment>>.broadcast();
      addTearDown(nunca.close);
      await tester.pumpWidget(
        MaterialApp(
          home: AdminPagosPage(
            source: _FakeSource(pendingBuilder: () => nunca.stream),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('PAGOS'), findsOneWidget);
    });

    testWidgets('un índice faltante se muestra compacto y copiable', (
      tester,
    ) async {
      final copiado = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiado.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pump(
        tester,
        _FakeSource(
          pendingBuilder: () => Stream<List<Payment>>.error(
            Exception('The query requires an index. Create it here: https://x'),
          ),
        ),
      );

      expect(find.text('FALTA CREAR UN ÍNDICE'), findsOneWidget);
      expect(find.text(indiceRequeridoPagos), findsOneWidget);
      expect(find.textContaining('https://x'), findsNothing);
      expect(find.textContaining('consola'), findsNothing);

      await tester.tap(_k('admin-pagos-copiar-indice'));
      await tester.pump();
      expect(copiado, [indiceRequeridoPagos]);
      await tester.pumpAndSettle();
    });

    testWidgets(
      'otros errores muestran un mensaje amable y permiten reintentar',
      (tester) async {
        var intentos = 0;
        await _pump(
          tester,
          _FakeSource(
            pendingBuilder: () {
              intentos++;
              // El primer stream es el del contador; el segundo, el de la lista.
              return intentos <= 2
                  ? Stream<List<Payment>>.error(StateError('permission-denied'))
                  : Stream.value([_pago('p1')]);
            },
          ),
        );

        expect(find.text('ERROR CARGANDO PAGOS'), findsOneWidget);
        expect(find.textContaining('permission-denied'), findsNothing);
        expect(find.textContaining('StateError'), findsNothing);

        await tester.tap(_k('admin-pagos-reintentar'));
        await tester.pumpAndSettle();

        expect(find.text('ERROR CARGANDO PAGOS'), findsNothing);
        expect(_k('admin-pagos-card-p1'), findsOneWidget);
      },
    );
  });

  group('aprobar', () {
    testWidgets('confirma en una hoja, muestra Procesando y el aviso', (
      tester,
    ) async {
      final gate = Completer<void>();
      final source = _FakeSource(pending: [_pago('p1')])
        ..onAprobar = (_) => gate.future;
      await _pump(tester, source);

      await tester.tap(_k('admin-pagos-aprobar-p1'));
      await tester.pumpAndSettle();

      // Es una hoja inferior, no un AlertDialog.
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('APROBAR PAGO'), findsOneWidget);
      expect(
        tester.widget<Text>(_k('admin-pagos-aprobar-texto')).data,
        '¿Aprobar el pago de Matrícula por \$25.000 de Valentina Soto?\n\n'
        'Esto activará/extenderá su membresía automáticamente.',
      );

      await tester.tap(_k('admin-pagos-aprobar-confirmar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(source.aprobadas, ['p1']);
      expect(_k('admin-pagos-procesando'), findsOneWidget);
      expect(find.text('Procesando...'), findsOneWidget);

      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(_k('admin-pagos-procesando'), findsNothing);
      expect(find.text('Pago de Valentina Soto aprobado'), findsOneWidget);
    });

    testWidgets('cancelar no aprueba nada', (tester) async {
      final source = _FakeSource(pending: [_pago('p1')]);
      await _pump(tester, source);

      await tester.tap(_k('admin-pagos-aprobar-p1'));
      await tester.pumpAndSettle();
      await tester.tap(_k('admin-pagos-aprobar-cancelar'));
      await tester.pumpAndSettle();

      expect(source.aprobadas, isEmpty);
      expect(find.text('APROBAR PAGO'), findsNothing);
      expect(_k('admin-pagos-procesando'), findsNothing);
    });

    testWidgets('si falla muestra el error y quita el overlay', (tester) async {
      final source = _FakeSource(pending: [_pago('p1')])
        ..onAprobar = (_) async => throw Exception('boom');
      await _pump(tester, source);

      await tester.tap(_k('admin-pagos-aprobar-p1'));
      await tester.pumpAndSettle();
      await tester.tap(_k('admin-pagos-aprobar-confirmar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(_k('admin-pagos-procesando'), findsNothing);
      expect(find.text('Error al aprobar el pago: boom'), findsOneWidget);
    });
  });

  group('rechazar', () {
    testWidgets('exige un motivo y lo envía sin espacios sobrantes', (
      tester,
    ) async {
      final source = _FakeSource(pending: [_pago('p1')]);
      await _pump(tester, source);

      await tester.tap(_k('admin-pagos-rechazar-p1'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('RECHAZAR PAGO'), findsOneWidget);
      expect(
        tester.widget<Text>(_k('admin-pagos-rechazar-texto')).data,
        'Rechazar el pago de Matrícula por \$25.000 de Valentina Soto',
      );

      // Sin motivo: validación y la hoja sigue abierta.
      await tester.tap(_k('admin-pagos-rechazar-confirmar'));
      await tester.pumpAndSettle();
      expect(find.text('Por favor ingresa un motivo'), findsOneWidget);
      expect(source.rechazadas, isEmpty);

      // Solo espacios tampoco vale.
      await tester.enterText(_k('admin-pagos-motivo'), '   ');
      await tester.tap(_k('admin-pagos-rechazar-confirmar'));
      await tester.pumpAndSettle();
      expect(find.text('Por favor ingresa un motivo'), findsOneWidget);
      expect(source.rechazadas, isEmpty);

      await tester.enterText(
        _k('admin-pagos-motivo'),
        '  Comprobante ilegible ',
      );
      await tester.tap(_k('admin-pagos-rechazar-confirmar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(source.rechazadas, [('p1', 'Comprobante ilegible')]);
      expect(find.text('Pago de Valentina Soto rechazado'), findsOneWidget);
      expect(_k('admin-pagos-procesando'), findsNothing);
    });

    testWidgets('cancelar no rechaza nada', (tester) async {
      final source = _FakeSource(pending: [_pago('p1')]);
      await _pump(tester, source);

      await tester.tap(_k('admin-pagos-rechazar-p1'));
      await tester.pumpAndSettle();
      await tester.enterText(_k('admin-pagos-motivo'), 'Algo');
      await tester.tap(_k('admin-pagos-rechazar-cancelar'));
      await tester.pumpAndSettle();

      expect(source.rechazadas, isEmpty);
      expect(find.text('RECHAZAR PAGO'), findsNothing);
    });
  });

  group('comprobante', () {
    testWidgets('sin subir muestra el aviso', (tester) async {
      await _pump(
        tester,
        _FakeSource(pending: [_pago('p1', receiptUrl: 'pending_upload')]),
      );

      await tester.tap(_k('admin-pagos-comprobante-p1'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(find.text('COMPROBANTE'), findsWidgets);
      expect(find.text('Comprobante pendiente de subida'), findsOneWidget);
      expect(
        find.text('El archivo aún no se ha subido a Storage'),
        findsOneWidget,
      );

      await tester.tap(_k('admin-pagos-comprobante-cerrar'));
      await tester.pumpAndSettle();
      expect(find.text('Comprobante pendiente de subida'), findsNothing);
    });

    testWidgets('PDF: botón Abrir PDF con su aviso y la URL', (tester) async {
      const url = 'https://example.com/receipts/pago.pdf?alt=media';
      await _pump(tester, _FakeSource(pending: [_pago('p1', receiptUrl: url)]));

      await tester.tap(_k('admin-pagos-comprobante-p1'));
      await tester.pumpAndSettle();

      expect(find.text('Comprobante PDF'), findsOneWidget);
      expect(find.text(url), findsOneWidget);
      expect(_k('admin-pagos-pdf-aviso'), findsNothing);

      await tester.tap(_k('admin-pagos-abrir-pdf'));
      await tester.pump();

      expect(
        find.text('Copia la URL de la consola para abrir el PDF'),
        findsOneWidget,
      );
    });

    testWidgets('imagen que no carga muestra un error simple', (tester) async {
      await _pump(
        tester,
        _FakeSource(
          approved: [
            _pago(
              'a1',
              status: PaymentStatus.approved,
              receiptUrl: 'https://example.com/no-existe.jpg',
            ),
          ],
        ),
      );
      await tester.tap(find.text('APROBADOS'));
      await tester.pumpAndSettle();

      await tester.tap(_k('admin-pagos-comprobante-a1'));
      await tester.pumpAndSettle();

      expect(find.text('Error al cargar el comprobante'), findsOneWidget);
      expect(
        find.text('El archivo no está disponible o no se pudo cargar'),
        findsOneWidget,
      );
      expect(find.textContaining('consola'), findsNothing);
      expect(find.textContaining('Error:'), findsNothing);
    });
  });

  group('actualizar', () {
    testWidgets('pull-to-refresh muestra el indicador y el aviso', (
      tester,
    ) async {
      await _pump(tester, _FakeSource(pending: [_pago('p1')]));

      await tester.drag(find.byType(ListView).first, const Offset(0, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_k('admin-pagos-refreshing'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(_k('admin-pagos-refreshing'), findsNothing);
      expect(find.text('Lista actualizada'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });
  });
}
