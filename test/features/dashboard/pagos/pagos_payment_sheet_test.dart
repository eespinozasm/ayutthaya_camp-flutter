import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/pagos_medio_tile.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/pagos_payment_sheet.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/pagos_receipt_picker.dart';
import 'package:ayutthaya_camp/features/payments/models/payment.dart';
import 'package:ayutthaya_camp/features/plans/models/plan.dart';
import 'package:ayutthaya_camp/features/plans/viewmodels/plan_viewmodel.dart';

import 'pagos_test_fonts.dart';

/// PNG válido de 1x1 para la vista previa.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

Plan _plan(
  String id,
  String name,
  double price, {
  int? clases,
  String description = '',
}) {
  return Plan(
    id: id,
    name: name,
    price: price,
    durationDays: 30,
    description: description,
    classesPerMonth: clases,
    createdAt: DateTime(2026, 1, 1),
  );
}

final _ilimitado = _plan('ilimitado', 'Plan Ilimitado', 45000);
final _doce = _plan('doce', 'Plan 12 Clases', 35000, clases: 12);

class _FakePlanVM extends Fake implements PlanViewModel {
  final Stream<List<Plan>> Function() planes;
  final Future<double?> Function() precio;
  int suscripciones = 0;

  _FakePlanVM({
    Stream<List<Plan>> Function()? planes,
    Future<double?> Function()? precio,
  }) : planes = planes ?? (() => Stream.value([_ilimitado, _doce])),
       precio = precio ?? (() async => 25000);

  @override
  Stream<List<Plan>> getActivePlans() {
    final origen = planes();
    return Stream<List<Plan>>.multi((c) {
      suscripciones++;
      final sub = origen.listen(c.add, onError: c.addError, onDone: c.close);
      c.onCancel = sub.cancel;
    });
  }

  @override
  Future<double?> getRegistrationPrice() => precio();
}

class _FakeSelector implements SelectorComprobante {
  ResultadoSeleccion galeriaResultado = const ResultadoSeleccion.cancelado();
  ResultadoSeleccion documentoResultado = const ResultadoSeleccion.cancelado();
  ResultadoSeleccion camaraResultado = const ResultadoSeleccion.cancelado();
  int ajustes = 0;

  @override
  Future<ResultadoSeleccion> galeria() async => galeriaResultado;

  @override
  Future<ResultadoSeleccion> documento() async => documentoResultado;

  @override
  Future<ResultadoSeleccion> camara() async => camaraResultado;

  @override
  Future<void> abrirAjustes() async => ajustes++;
}

class _Harness {
  final _FakePlanVM planVM;
  final _FakeSelector selector;
  final List<PagoParaEnviar> enviados = [];
  Completer<void>? espera;
  Object? falla;

  _Harness({_FakePlanVM? planVM, _FakeSelector? selector})
    : planVM = planVM ?? _FakePlanVM(),
      selector = selector ?? _FakeSelector();
}

void _vista(WidgetTester tester, {double alto = 1700}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(375, alto);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<_Harness> _abrir(
  WidgetTester tester,
  PaymentType tipo, {
  _Harness? harness,
  double alto = 1700,
}) async {
  final h = harness ?? _Harness();
  _vista(tester, alto: alto);
  await tester.pumpWidget(
    Provider<PlanViewModel>.value(
      value: h.planVM,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showDashSheet<void>(
                  context,
                  builder: (_) => PaymentReceiptModal(
                    tipo: tipo,
                    selector: h.selector,
                    onSubmit: (pago) async {
                      h.enviados.add(pago);
                      if (h.falla != null) throw h.falla!;
                      await h.espera?.future;
                    },
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return h;
}

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.ensureVisible(find.text(texto));
  await tester.pumpAndSettle();
  await tester.tap(find.text(texto));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    // Los view models falsos no son ChangeNotifier reales: se inyectan con
    // Provider.value y se desactiva el chequeo de tipos "Listenable".
    Provider.debugCheckInvalidValueType = null;
    await cargarFuentesReales();
  });

  group('mensualidad', () {
    testWidgets('planes como tarjetas con nombre, detalle y precio', (
      tester,
    ) async {
      await _abrir(tester, PaymentType.monthly);

      expect(find.text('PAGAR MENSUALIDAD'), findsOneWidget);
      expect(find.text('ELIGE TU PLAN'), findsOneWidget);
      expect(find.text('PLAN ILIMITADO'), findsOneWidget);
      expect(find.text('Todas las clases · 30 días'), findsOneWidget);
      expect(find.text(r'$45.000'), findsOneWidget);
      expect(find.text('PLAN 12 CLASES'), findsOneWidget);
      expect(find.text('12 clases al mes · 30 días'), findsOneWidget);
      expect(find.text(r'$35.000'), findsOneWidget);
      // Ya no es un desplegable.
      expect(find.byType(DropdownButtonFormField<Plan>), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('la descripción del plan se muestra si existe', (tester) async {
      final h = _Harness(
        planVM: _FakePlanVM(
          planes: () => Stream.value([
            _plan('a', 'Plan Libre', 40000, description: 'Entrena sin límites'),
          ]),
        ),
      );
      await _abrir(tester, PaymentType.monthly, harness: h);
      expect(find.text('Entrena sin límites'), findsOneWidget);
    });

    testWidgets('sin plan elegido no hay total; al elegir aparece y cambia', (
      tester,
    ) async {
      await _abrir(tester, PaymentType.monthly);
      expect(find.text('TOTAL A PAGAR'), findsNothing);

      await tester.tap(find.text('PLAN ILIMITADO'));
      await tester.pumpAndSettle();
      expect(find.text('TOTAL A PAGAR'), findsOneWidget);
      // $45.000 en la tarjeta y en el total.
      expect(find.text(r'$45.000'), findsNWidgets(2));

      await tester.tap(find.text('PLAN 12 CLASES'));
      await tester.pumpAndSettle();
      expect(find.text(r'$35.000'), findsNWidgets(2));
      expect(find.text(r'$45.000'), findsOneWidget);
    });

    testWidgets('elegir un plan no vuelve a suscribir el stream de planes', (
      tester,
    ) async {
      final h = await _abrir(tester, PaymentType.monthly);
      expect(h.planVM.suscripciones, 1);

      await tester.tap(find.text('PLAN ILIMITADO'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PLAN 12 CLASES'));
      await tester.pumpAndSettle();

      expect(h.planVM.suscripciones, 1);
      // Y nunca volvió el spinner de carga.
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('enviar sin plan pide elegir uno', (tester) async {
      final h = await _abrir(tester, PaymentType.monthly);
      await _tocar(tester, 'ENVIAR COMPROBANTE');

      expect(find.text('Por favor selecciona un plan'), findsOneWidget);
      expect(h.enviados, isEmpty);
    });

    testWidgets('con plan pero sin comprobante pide el comprobante', (
      tester,
    ) async {
      final h = await _abrir(tester, PaymentType.monthly);
      await tester.tap(find.text('PLAN ILIMITADO'));
      await tester.pumpAndSettle();
      await _tocar(tester, 'ENVIAR COMPROBANTE');

      expect(find.text('Por favor selecciona un comprobante'), findsOneWidget);
      expect(h.enviados, isEmpty);
    });

    testWidgets('el aviso desaparece al elegir un plan', (tester) async {
      await _abrir(tester, PaymentType.monthly);
      await _tocar(tester, 'ENVIAR COMPROBANTE');
      expect(find.text('Por favor selecciona un plan'), findsOneWidget);

      await tester.tap(find.text('PLAN ILIMITADO'));
      await tester.pumpAndSettle();
      expect(find.text('Por favor selecciona un plan'), findsNothing);
    });

    testWidgets('flujo completo: elige plan y comprobante y envía', (
      tester,
    ) async {
      final h = _Harness();
      h.selector.galeriaResultado = ResultadoSeleccion.elegido(
        ComprobanteElegido(bytes: _png, nombre: 'transfer.png'),
      );
      await _abrir(tester, PaymentType.monthly, harness: h);

      await tester.tap(find.text('PLAN 12 CLASES'));
      await tester.pumpAndSettle();
      await _tocar(tester, 'GALERÍA');

      // Vista previa y opción de quitar el archivo.
      expect(find.byType(PagosComprobantePreview), findsOneWidget);
      expect(find.text('ELIMINAR ARCHIVO'), findsOneWidget);
      expect(find.text('GALERÍA'), findsNothing);

      await _tocar(tester, 'ENVIAR COMPROBANTE');

      expect(h.enviados, hasLength(1));
      final pago = h.enviados.single;
      expect(pago.monto, 35000);
      expect(pago.nombrePlan, 'Plan 12 Clases');
      expect(pago.planId, 'doce');
      expect(pago.planMatricula, isNull);
      expect(pago.bytes, _png);
      expect(pago.nombreArchivo, 'transfer.png');
      expect(pago.archivo, isNull);
      expect(
        DateUtils.isSameDay(pago.fecha, DateTime.now()),
        isTrue,
        reason: 'la fecha del pago parte en hoy',
      );
      // La hoja se cierra al terminar.
      expect(find.byType(PaymentReceiptModal), findsNothing);
    });

    testWidgets('en efectivo: sin comprobante ni fecha, y se envía', (
      tester,
    ) async {
      final h = await _abrir(tester, PaymentType.monthly);
      await _tocar(tester, 'Efectivo');
      expect(find.text('COMPROBANTE'), findsNothing);
      expect(find.text('FECHA DEL PAGO'), findsNothing);
      expect(find.textContaining('paga en el gimnasio'), findsOneWidget);

      await _tocar(tester, 'PAGARÉ EN EFECTIVO');
      expect(find.text('Por favor selecciona un plan'), findsOneWidget);

      await _tocar(tester, 'PLAN 12 CLASES');
      await _tocar(tester, 'PAGARÉ EN EFECTIVO');
      final pago = h.enviados.single;
      expect(pago.metodo, PaymentMethod.cash);
      expect(pago.planId, 'doce');
      expect(pago.bytes, isNull);
      expect(find.byType(PaymentReceiptModal), findsNothing);
    });

    testWidgets('Webpay se ve como medio de pago, apagado y con "Pronto"', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      final h = await _abrir(tester, PaymentType.monthly);
      expect(find.text('Webpay'), findsOneWidget);
      expect(find.text('PRONTO'), findsOneWidget);
      expect(
        tester.getSemantics(
          find.byWidgetPredicate(
            (w) => w is MedioDePagoTile && w.medio == PaymentMethod.webpay,
          ),
        ),
        containsSemantics(
          label: 'Webpay, pronto',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );

      // Tocarlo no elige nada: sigue el medio que estaba.
      await _tocar(tester, 'Webpay');
      expect(find.text('ENVIAR COMPROBANTE'), findsOneWidget);
      await _tocar(tester, 'Efectivo');
      await _tocar(tester, 'Webpay');
      expect(find.text('PAGARÉ EN EFECTIVO'), findsOneWidget);
      expect(h.enviados, isEmpty);
      semantica.dispose();
    });

    testWidgets('volver a transferencia conserva el comprobante', (
      tester,
    ) async {
      final h = _Harness();
      h.selector.galeriaResultado = ResultadoSeleccion.elegido(
        ComprobanteElegido(bytes: _png, nombre: 'a.png'),
      );
      await _abrir(tester, PaymentType.monthly, harness: h);
      await _tocar(tester, 'GALERÍA');
      await _tocar(tester, 'Efectivo');
      await _tocar(tester, 'Transferencia');
      expect(find.byType(PagosComprobantePreview), findsOneWidget);
    });

    testWidgets('eliminar archivo vuelve a mostrar los tres orígenes', (
      tester,
    ) async {
      final h = _Harness();
      h.selector.camaraResultado = ResultadoSeleccion.elegido(
        ComprobanteElegido(bytes: _png, nombre: 'foto.png'),
      );
      await _abrir(tester, PaymentType.monthly, harness: h);

      await _tocar(tester, 'CÁMARA');
      expect(find.text('ELIMINAR ARCHIVO'), findsOneWidget);

      await _tocar(tester, 'ELIMINAR ARCHIVO');
      expect(find.byType(PagosComprobantePreview), findsNothing);
      expect(find.text('GALERÍA'), findsOneWidget);
      expect(find.text('DOCUMENTO'), findsOneWidget);
      expect(find.text('CÁMARA'), findsOneWidget);
    });

    testWidgets('un PDF se muestra como ficha con su nombre', (tester) async {
      final h = _Harness();
      h.selector.documentoResultado = ResultadoSeleccion.elegido(
        ComprobanteElegido(bytes: _png, nombre: 'comprobante.PDF'),
      );
      await _abrir(tester, PaymentType.monthly, harness: h);

      await _tocar(tester, 'DOCUMENTO');
      expect(find.text('Documento PDF seleccionado'), findsOneWidget);
      expect(find.text('comprobante.PDF'), findsOneWidget);
    });

    testWidgets('cancelar el selector no cambia nada', (tester) async {
      await _abrir(tester, PaymentType.monthly);
      await _tocar(tester, 'GALERÍA');
      expect(find.text('GALERÍA'), findsOneWidget);
      expect(find.text('ELIMINAR ARCHIVO'), findsNothing);
    });

    testWidgets('permiso denegado: aviso dentro de la hoja con acceso a ajustes', (
      tester,
    ) async {
      final h = _Harness();
      h.selector.galeriaResultado = const ResultadoSeleccion.permisoDenegado(
        'Necesitas habilitar los permisos de almacenamiento en la configuración',
      );
      await _abrir(tester, PaymentType.monthly, harness: h);

      await _tocar(tester, 'GALERÍA');
      expect(
        find.text(
          'Necesitas habilitar los permisos de almacenamiento en la configuración',
        ),
        findsOneWidget,
      );
      await _tocar(tester, 'ABRIR');
      expect(h.selector.ajustes, 1);
    });

    testWidgets('error del selector se muestra sin ofrecer ajustes', (
      tester,
    ) async {
      final h = _Harness();
      h.selector.documentoResultado = const ResultadoSeleccion.error(
        'Error: No se pudo leer el archivo',
      );
      await _abrir(tester, PaymentType.monthly, harness: h);

      await _tocar(tester, 'DOCUMENTO');
      expect(find.text('Error: No se pudo leer el archivo'), findsOneWidget);
      expect(find.text('ABRIR'), findsNothing);
    });

    testWidgets('mientras envía muestra carga y no permite un segundo envío', (
      tester,
    ) async {
      final h = _Harness()..espera = Completer<void>();
      h.selector.galeriaResultado = ResultadoSeleccion.elegido(
        ComprobanteElegido(bytes: _png, nombre: 'a.png'),
      );
      await _abrir(tester, PaymentType.monthly, harness: h);

      await tester.tap(find.text('PLAN ILIMITADO'));
      await tester.pumpAndSettle();
      await _tocar(tester, 'GALERÍA');

      await tester.ensureVisible(find.text('ENVIAR COMPROBANTE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ENVIAR COMPROBANTE'));
      await tester.pump();

      expect(h.enviados, hasLength(1));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('ENVIAR COMPROBANTE'), findsNothing);
      // El botón quedó bloqueado: tocar el spinner no reenvía.
      await tester.tap(find.byType(CircularProgressIndicator));
      await tester.pump();
      expect(h.enviados, hasLength(1));

      h.espera!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(PaymentReceiptModal), findsNothing);
    });

    testWidgets('si el envío falla la hoja sigue abierta con el error limpio', (
      tester,
    ) async {
      final h = _Harness()..falla = Exception('sin conexión');
      h.selector.galeriaResultado = ResultadoSeleccion.elegido(
        ComprobanteElegido(bytes: _png, nombre: 'a.png'),
      );
      await _abrir(tester, PaymentType.monthly, harness: h);

      await tester.tap(find.text('PLAN ILIMITADO'));
      await tester.pumpAndSettle();
      await _tocar(tester, 'GALERÍA');
      await _tocar(tester, 'ENVIAR COMPROBANTE');

      expect(find.byType(PaymentReceiptModal), findsOneWidget);
      expect(find.text('Error: sin conexión'), findsOneWidget);
      expect(find.text('ENVIAR COMPROBANTE'), findsOneWidget);
    });

    testWidgets('el cierre con la X cierra la hoja', (tester) async {
      await _abrir(tester, PaymentType.monthly);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(PaymentReceiptModal), findsNothing);
    });

    testWidgets('el selector de fecha abre el calendario y conserva la fecha', (
      tester,
    ) async {
      await _abrir(tester, PaymentType.monthly);
      expect(find.text('FECHA DEL PAGO'), findsOneWidget);

      await _tocar(tester, 'FECHA DEL PAGO');
      expect(find.byType(DatePickerDialog), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(find.byType(PaymentReceiptModal), findsOneWidget);
    });
  });

  group('estados de carga de planes', () {
    testWidgets('cargando: spinner', (tester) async {
      final controlador = StreamController<List<Plan>>();
      addTearDown(controlador.close);
      final h = _Harness(planVM: _FakePlanVM(planes: () => controlador.stream));
      _vista(tester);
      await tester.pumpWidget(
        Provider<PlanViewModel>.value(
          value: h.planVM,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PaymentReceiptModal(
                  tipo: PaymentType.monthly,
                  onSubmit: (_) async {},
                  selector: h.selector,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('error: mensaje sin el prefijo Exception', (tester) async {
      final h = _Harness(
        planVM: _FakePlanVM(
          planes: () => Stream.error(Exception('permission-denied')),
        ),
      );
      await _abrir(tester, PaymentType.monthly, harness: h);
      expect(
        find.text('Error al cargar planes: permission-denied'),
        findsOneWidget,
      );
    });

    testWidgets('sin planes: No hay planes disponibles', (tester) async {
      final h = _Harness(planVM: _FakePlanVM(planes: () => Stream.value([])));
      await _abrir(tester, PaymentType.monthly, harness: h);
      expect(find.text('No hay planes disponibles'), findsOneWidget);
    });
  });

  group('matrícula', () {
    testWidgets('título, precio de matrícula y total = matrícula + plan', (
      tester,
    ) async {
      await _abrir(tester, PaymentType.enrollment);

      expect(find.text('MATRÍCULA'), findsOneWidget);
      // Antes de elegir plan el total es solo la matrícula.
      expect(find.text('TOTAL A PAGAR'), findsOneWidget);
      expect(find.text(r'$25.000'), findsNWidgets(2));

      await tester.tap(find.text('PLAN ILIMITADO'));
      await tester.pumpAndSettle();

      expect(find.text('Matrícula'), findsOneWidget);
      expect(find.text(r'$70.000'), findsOneWidget);
      // Línea del plan en el desglose.
      expect(find.text('Plan Ilimitado'), findsOneWidget);
    });

    testWidgets('mientras carga el precio: Cargando información...', (
      tester,
    ) async {
      final precio = Completer<double?>();
      final h = _Harness(planVM: _FakePlanVM(precio: () => precio.future));
      _vista(tester);
      await tester.pumpWidget(
        Provider<PlanViewModel>.value(
          value: h.planVM,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PaymentReceiptModal(
                  tipo: PaymentType.enrollment,
                  onSubmit: (_) async {},
                  selector: h.selector,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Cargando información...'), findsOneWidget);
      expect(find.text('PLAN ILIMITADO'), findsNothing);

      precio.complete(25000);
      await tester.pumpAndSettle();
      expect(find.text('Cargando información...'), findsNothing);
      expect(find.text('PLAN ILIMITADO'), findsOneWidget);
    });

    testWidgets('sin precio de matrícula: Error al cargar el precio', (
      tester,
    ) async {
      final h = _Harness(planVM: _FakePlanVM(precio: () async => null));
      await _abrir(tester, PaymentType.enrollment, harness: h);
      expect(
        find.text('Error al cargar el precio de matrícula'),
        findsOneWidget,
      );
      expect(find.text('PLAN ILIMITADO'), findsNothing);
    });

    testWidgets('si falla la carga del precio también muestra el error', (
      tester,
    ) async {
      final h = _Harness(
        planVM: _FakePlanVM(precio: () async => throw Exception('boom')),
      );
      await _abrir(tester, PaymentType.enrollment, harness: h);
      expect(
        find.text('Error al cargar el precio de matrícula'),
        findsOneWidget,
      );
    });

    testWidgets('envío: Matrícula como plan y el plan elegido aparte', (
      tester,
    ) async {
      final h = _Harness();
      h.selector.galeriaResultado = ResultadoSeleccion.elegido(
        ComprobanteElegido(bytes: _png, nombre: 'm.png'),
      );
      await _abrir(tester, PaymentType.enrollment, harness: h);

      await tester.tap(find.text('PLAN ILIMITADO'));
      await tester.pumpAndSettle();
      await _tocar(tester, 'GALERÍA');
      await _tocar(tester, 'ENVIAR COMPROBANTE');

      final pago = h.enviados.single;
      expect(pago.monto, 70000);
      expect(pago.nombrePlan, 'Matrícula');
      expect(pago.planMatricula, 'Plan Ilimitado');
      expect(pago.planId, 'ilimitado');
    });
  });

  testWidgets('la hoja cabe en 375 x 812 y se puede recorrer', (tester) async {
    final h = _Harness();
    h.selector.galeriaResultado = ResultadoSeleccion.elegido(
      ComprobanteElegido(bytes: _png, nombre: 'a.png'),
    );
    await _abrir(tester, PaymentType.enrollment, harness: h, alto: 812);

    await tester.tap(find.text('PLAN ILIMITADO'));
    await tester.pumpAndSettle();
    await _tocar(tester, 'GALERÍA');
    await _tocar(tester, 'ENVIAR COMPROBANTE');

    expect(tester.takeException(), isNull);
    expect(h.enviados, hasLength(1));
  });

  testWidgets('con texto grande tampoco desborda', (tester) async {
    _vista(tester, alto: 812);
    final h = _Harness();
    await tester.pumpWidget(
      Provider<PlanViewModel>.value(
        value: h.planVM,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDashSheet<void>(
                  context,
                  builder: (_) => PaymentReceiptModal(
                    tipo: PaymentType.enrollment,
                    selector: h.selector,
                    onSubmit: (_) async {},
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PLAN ILIMITADO'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
