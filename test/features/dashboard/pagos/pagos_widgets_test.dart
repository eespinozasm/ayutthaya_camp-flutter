import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/pagos_logic.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/pagos_widgets.dart';
import 'package:ayutthaya_camp/features/payments/models/payment.dart';

import 'pagos_test_fonts.dart';

Payment _pago({
  String id = 'p1',
  PaymentType type = PaymentType.monthly,
  PaymentStatus status = PaymentStatus.approved,
  double amount = 45000,
  String plan = 'Plan Ilimitado',
  String? enrollmentPlan,
  String? motivo,
  DateTime? fecha,
}) {
  return Payment(
    id: id,
    userId: 'u1',
    userName: 'Ana',
    userEmail: 'ana@test.cl',
    type: type,
    amount: amount,
    plan: plan,
    enrollmentPlan: enrollmentPlan,
    paymentDate: fecha ?? DateTime(2026, 12, 8),
    receiptUrl: 'https://x/y.jpg',
    status: status,
    rejectionReason: motivo,
    createdAt: DateTime(2026, 12, 8),
  );
}

void _vista(WidgetTester tester, {double ancho = 375, double alto = 900}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(ancho, alto);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _montar(WidgetTester tester, Widget hijo) async {
  _vista(tester);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        backgroundColor: DashColors.bg,
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: hijo,
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('PagosChip mide lo que su texto, no el ancho disponible', (
    tester,
  ) async {
    await _montar(
      tester,
      const Align(
        alignment: Alignment.centerLeft,
        child: PagosChip(label: 'Activa', tono: PagosTono.verde),
      ),
    );
    final ancho = tester.getSize(find.byType(PagosChip)).width;
    expect(ancho, lessThan(120));
    expect(tester.getSize(find.byType(PagosChip)).height, 24);
  });

  group('PagosMembershipCard', () {
    testWidgets(
      'activa: anillo con los días, chip verde y fecha de vencimiento',
      (tester) async {
        await _montar(
          tester,
          PagosMembershipCard(
            status: 'active',
            vence: DateTime(2027, 1, 8),
            dias: 18,
          ),
        );

        expect(find.text('18'), findsOneWidget);
        expect(find.text('DÍAS'), findsOneWidget);
        expect(find.text('TU MEMBRESÍA'), findsOneWidget);
        expect(find.text('ACTIVA'), findsOneWidget);
        expect(
          find.textContaining('Vence el 8 ene 2027', findRichText: true),
          findsOneWidget,
        );
        // 18 días: sin aviso de vencimiento cercano.
        expect(find.textContaining('vence en'), findsNothing);

        final chip = tester.widget<PagosChip>(find.byType(PagosChip));
        expect(chip.tono, PagosTono.verde);
      },
    );

    testWidgets('vencida: chip rojo y 0 días', (tester) async {
      await _montar(
        tester,
        PagosMembershipCard(
          status: 'expired',
          vence: DateTime(2026, 12, 1),
          dias: -20,
        ),
      );

      expect(find.text('0'), findsOneWidget);
      expect(find.text('VENCIDA'), findsOneWidget);
      expect(
        tester.widget<PagosChip>(find.byType(PagosChip)).tono,
        PagosTono.rojo,
      );
      expect(
        find.textContaining('Vence el 1 dic 2026', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('pendiente sin fecha: chip ámbar y guion en el anillo', (
      tester,
    ) async {
      await _montar(
        tester,
        const PagosMembershipCard(status: 'pending', vence: null, dias: 0),
      );

      expect(find.text('–'), findsOneWidget);
      expect(find.text('PENDIENTE'), findsOneWidget);
      expect(find.textContaining('Vence el', findRichText: true), findsNothing);
      expect(
        tester.widget<PagosChip>(find.byType(PagosChip)).tono,
        PagosTono.ambar,
      );
    });

    testWidgets('vencimiento cercano (1 a 7 días) muestra el aviso', (
      tester,
    ) async {
      await _montar(
        tester,
        PagosMembershipCard(
          status: 'active',
          vence: DateTime(2026, 12, 26),
          dias: 5,
        ),
      );
      expect(find.text('Tu membresía vence en 5 días'), findsOneWidget);
    });

    testWidgets('un día singulariza el aviso', (tester) async {
      await _montar(
        tester,
        PagosMembershipCard(
          status: 'active',
          vence: DateTime(2026, 12, 22),
          dias: 1,
        ),
      );
      expect(find.text('Tu membresía vence en 1 día'), findsOneWidget);
    });

    testWidgets('sin matrícula: mensaje y sin anillo ni chip', (tester) async {
      await _montar(
        tester,
        const PagosMembershipCard(status: 'none', vence: null, dias: 0),
      );

      expect(
        find.text('Aún no te has matriculado en el gimnasio'),
        findsOneWidget,
      );
      expect(find.byType(PagosChip), findsNothing);
      expect(find.text('DÍAS'), findsNothing);
    });
  });

  group('PagosActionCard', () {
    testWidgets('matricularse: botón habilitado que abre la hoja', (
      tester,
    ) async {
      var abiertas = 0;
      await _montar(
        tester,
        PagosActionCard(
          accion: PagosAccion.matricularse,
          onSubirComprobante: () => abiertas++,
        ),
      );

      expect(find.text('MATRICULARSE'), findsOneWidget);
      expect(find.text('PAGAR CON WEBPAY'), findsNothing);
      await tester.tap(find.text('MATRICULARSE'));
      expect(abiertas, 1);
    });

    testWidgets('pagar mensualidad: muestra el monto en grande si se conoce', (
      tester,
    ) async {
      var abiertas = 0;
      await _montar(
        tester,
        PagosActionCard(
          accion: PagosAccion.pagarMensualidad,
          monto: 45000,
          onSubirComprobante: () => abiertas++,
        ),
      );

      expect(find.text('RENUEVA TU MENSUALIDAD'), findsOneWidget);
      expect(find.text(r'$45.000'), findsOneWidget);
      expect(find.text('CLP'), findsOneWidget);
      await tester.tap(find.text('PAGAR MENSUALIDAD'));
      expect(abiertas, 1);
    });

    testWidgets('pagar mensualidad sin monto conocido no inventa uno', (
      tester,
    ) async {
      await _montar(
        tester,
        PagosActionCard(
          accion: PagosAccion.pagarMensualidad,
          onSubirComprobante: () {},
        ),
      );
      expect(find.text('CLP'), findsNothing);
      expect(find.text('PAGAR MENSUALIDAD'), findsOneWidget);
    });

    testWidgets('membresía vigente: botón deshabilitado con candado', (
      tester,
    ) async {
      var abiertas = 0;
      await _montar(
        tester,
        PagosActionCard(accion: PagosAccion.vigente, onSubirComprobante: null),
      );

      expect(find.text('MEMBRESÍA VIGENTE'), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      await tester.tap(find.text('MEMBRESÍA VIGENTE'));
      expect(abiertas, 0);
      expect(
        tester.widget<DashButton>(find.byType(DashButton)).onPressed,
        isNull,
      );
    });

    testWidgets('con Webpay: botón principal y comprobante como enlace', (
      tester,
    ) async {
      var comprobantes = 0;
      var webpay = 0;
      await _montar(
        tester,
        PagosActionCard(
          accion: PagosAccion.pagarMensualidad,
          monto: 45000,
          webpayHabilitado: true,
          onSubirComprobante: () => comprobantes++,
          onWebpay: () => webpay++,
        ),
      );

      expect(find.text('PAGAR CON WEBPAY'), findsOneWidget);
      expect(
        find.text('Débito, crédito o prepago · pago seguro con Transbank'),
        findsOneWidget,
      );
      // El botón de comprobante ya no es el principal.
      expect(find.text('PAGAR MENSUALIDAD'), findsNothing);

      await tester.tap(find.text('PAGAR CON WEBPAY'));
      expect(webpay, 1);
      expect(comprobantes, 0);

      await tester.tap(
        find.text('¿Pagaste por transferencia? Subir comprobante'),
      );
      expect(comprobantes, 1);
    });

    testWidgets('con Webpay pero membresía vigente: solo el botón bloqueado', (
      tester,
    ) async {
      await _montar(
        tester,
        PagosActionCard(
          accion: PagosAccion.vigente,
          webpayHabilitado: true,
          onSubirComprobante: null,
        ),
      );
      expect(find.text('PAGAR CON WEBPAY'), findsNothing);
      expect(find.text('MEMBRESÍA VIGENTE'), findsOneWidget);
    });
  });

  group('PagosPaymentTile', () {
    testWidgets('aprobado: monto con separador, tipo, estado y fecha', (
      tester,
    ) async {
      await _montar(tester, PagosPaymentTile(pago: _pago()));

      expect(find.text(r'$45.000'), findsOneWidget);
      expect(find.text('MENSUALIDAD'), findsOneWidget);
      expect(find.text('APROBADO'), findsOneWidget);
      expect(find.text('8 dic 2026'), findsOneWidget);
      expect(find.text('Plan Ilimitado'), findsOneWidget);

      final chips = tester
          .widgetList<PagosChip>(find.byType(PagosChip))
          .toList();
      expect(chips.map((c) => c.tono), [PagosTono.azul, PagosTono.verde]);
    });

    testWidgets('matrícula: chip morado y el plan elegido', (tester) async {
      await _montar(
        tester,
        PagosPaymentTile(
          pago: _pago(
            type: PaymentType.enrollment,
            amount: 70000,
            plan: 'Matrícula',
            enrollmentPlan: 'Plan Iniciado',
          ),
        ),
      );

      expect(find.text(r'$70.000'), findsOneWidget);
      expect(find.text('MATRÍCULA'), findsOneWidget);
      expect(find.text('Plan Iniciado'), findsOneWidget);
      expect(
        tester.widgetList<PagosChip>(find.byType(PagosChip)).first.tono,
        PagosTono.morado,
      );
    });

    testWidgets('pendiente: chip ámbar con texto explicativo', (tester) async {
      await _montar(
        tester,
        PagosPaymentTile(pago: _pago(status: PaymentStatus.pending)),
      );

      expect(find.text('PENDIENTE'), findsOneWidget);
      expect(find.text(textoPagoPendiente), findsOneWidget);
    });

    testWidgets('rechazado: chip rojo y motivo', (tester) async {
      await _montar(
        tester,
        PagosPaymentTile(
          pago: _pago(
            status: PaymentStatus.rejected,
            motivo: 'Comprobante ilegible',
          ),
        ),
      );

      expect(find.text('RECHAZADO'), findsOneWidget);
      expect(find.text('Motivo: Comprobante ilegible'), findsOneWidget);
      expect(find.text('ELIMINAR E INTENTAR NUEVAMENTE'), findsNothing);
    });

    testWidgets('rechazado sin motivo no muestra la nota', (tester) async {
      await _montar(
        tester,
        PagosPaymentTile(pago: _pago(status: PaymentStatus.rejected)),
      );
      expect(find.textContaining('Motivo'), findsNothing);
    });

    testWidgets('con problemas: un solo chip de estado y botón para eliminar', (
      tester,
    ) async {
      var eliminados = 0;
      await _montar(
        tester,
        PagosPaymentTile(
          pago: _pago(status: PaymentStatus.failed),
          onEliminarFallido: () => eliminados++,
        ),
      );

      expect(find.text('CON PROBLEMAS'), findsOneWidget);
      expect(find.text(textoPagoFallido), findsOneWidget);
      await tester.tap(find.text('ELIMINAR E INTENTAR NUEVAMENTE'));
      expect(eliminados, 1);
    });

    testWidgets('el botón de eliminar cabe sin recortarse en 375 pt', (
      tester,
    ) async {
      await _montar(
        tester,
        PagosPaymentTile(
          pago: _pago(status: PaymentStatus.failed),
          onEliminarFallido: () {},
        ),
      );

      final texto = tester.widget<Text>(
        find.text('ELIMINAR E INTENTAR NUEVAMENTE'),
      );
      final render = tester.renderObject<RenderBox>(
        find.text('ELIMINAR E INTENTAR NUEVAMENTE'),
      );
      final pintor = TextPainter(
        text: TextSpan(text: texto.data, style: texto.style),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout();
      expect(
        pintor.width,
        lessThanOrEqualTo(render.size.width + 0.5),
        reason: 'el texto no debe terminar con puntos suspensivos',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('montos grandes y nombres largos no desbordan', (tester) async {
      await _montar(
        tester,
        PagosPaymentTile(
          pago: _pago(
            amount: 1250000,
            plan: 'Plan Trimestral Ilimitado Con Todas Las Clases Incluidas',
            status: PaymentStatus.failed,
          ),
          onEliminarFallido: () {},
        ),
      );
      expect(find.text(r'$1.250.000'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('PagosHistorial', () {
    Widget historial(AsyncSnapshot<List<Payment>> snapshot) =>
        PagosHistorial(snapshot: snapshot, onEliminarFallido: (_) {});

    testWidgets('cargando: spinner', (tester) async {
      await _montar(
        tester,
        historial(const AsyncSnapshot<List<Payment>>.waiting()),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('error: mensaje sin el prefijo Exception', (tester) async {
      await _montar(
        tester,
        historial(
          AsyncSnapshot<List<Payment>>.withError(
            ConnectionState.active,
            Exception('permission-denied'),
          ),
        ),
      );
      expect(
        find.text('Error al cargar pagos: permission-denied'),
        findsOneWidget,
      );
    });

    testWidgets('vacío: mensaje', (tester) async {
      await _montar(
        tester,
        historial(
          const AsyncSnapshot<List<Payment>>.withData(
            ConnectionState.active,
            [],
          ),
        ),
      );
      expect(find.text('No tienes pagos registrados'), findsOneWidget);
    });

    testWidgets('con pagos: una fila por pago', (tester) async {
      await _montar(
        tester,
        historial(
          AsyncSnapshot<List<Payment>>.withData(ConnectionState.active, [
            _pago(id: 'a', amount: 45000),
            _pago(
              id: 'b',
              amount: 25000,
              type: PaymentType.enrollment,
              plan: 'Matrícula',
              fecha: DateTime(2026, 11, 10),
            ),
          ]),
        ),
      );
      expect(find.byType(PagosPaymentTile), findsNWidgets(2));
      expect(find.text(r'$45.000'), findsOneWidget);
      expect(find.text(r'$25.000'), findsOneWidget);
      expect(find.text('APROBADO'), findsNWidgets(2));
    });

    testWidgets('eliminar entrega el pago correcto', (tester) async {
      Payment? eliminado;
      await _montar(
        tester,
        PagosHistorial(
          snapshot: AsyncSnapshot<List<Payment>>.withData(
            ConnectionState.active,
            [_pago(id: 'ok'), _pago(id: 'malo', status: PaymentStatus.failed)],
          ),
          onEliminarFallido: (p) => eliminado = p,
        ),
      );
      await tester.tap(find.text('ELIMINAR E INTENTAR NUEVAMENTE'));
      expect(eliminado?.id, 'malo');
    });
  });

  group('PagosConfirmarEliminar', () {
    Future<void> abrir(
      WidgetTester tester,
      void Function(bool?) alCerrar,
    ) async {
      _vista(tester, alto: 812);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    alCerrar(
                      await showDashSheet<bool>(
                        context,
                        builder: (_) => const PagosConfirmarEliminar(),
                      ),
                    );
                  },
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra el texto de siempre en una hoja', (tester) async {
      await abrir(tester, (_) {});

      expect(find.text('¿ELIMINAR PAGO FALLIDO?'), findsOneWidget);
      expect(
        find.text(
          'Esto eliminará el registro del pago fallido y podrás intentar subir el comprobante nuevamente.',
        ),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('Eliminar devuelve true', (tester) async {
      bool? resultado;
      await abrir(tester, (r) => resultado = r);
      await tester.tap(find.text('ELIMINAR'));
      await tester.pumpAndSettle();
      expect(resultado, isTrue);
    });

    testWidgets('Cancelar devuelve false', (tester) async {
      bool? resultado;
      await abrir(tester, (r) => resultado = r);
      await tester.tap(find.text('CANCELAR'));
      await tester.pumpAndSettle();
      expect(resultado, isFalse);
    });
  });

  group('mostrarSnackPagos', () {
    testWidgets('muestra el mensaje tal cual en un snackbar flotante', (
      tester,
    ) async {
      _vista(tester, alto: 812);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => mostrarSnackPagos(
                  context,
                  'Pago eliminado. Puedes intentar subir el comprobante nuevamente.',
                  tipo: PagosSnackTipo.exito,
                ),
                child: const Text('mostrar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('mostrar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.text(
          'Pago eliminado. Puedes intentar subir el comprobante nuevamente.',
        ),
        findsOneWidget,
      );
      final snack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snack.behavior, SnackBarBehavior.floating);
    });
  });
}
