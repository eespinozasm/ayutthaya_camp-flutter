import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/pages/pagos_page.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/pagos_payment_sheet.dart';
import 'package:ayutthaya_camp/features/payments/models/payment.dart';
import 'package:ayutthaya_camp/features/payments/viewmodels/payment_viewmodel.dart';
import 'package:ayutthaya_camp/features/plans/models/plan.dart';
import 'package:ayutthaya_camp/features/plans/viewmodels/plan_viewmodel.dart';

import 'pagos_test_fonts.dart';

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'u1';

  @override
  String? get displayName => 'Ana Alumna';

  @override
  String? get email => 'ana@test.cl';
}

class _FakeAuth extends Fake implements AuthViewModel {
  User? usuario;
  final String estado;
  final DateTime? vence;

  _FakeAuth({this.usuario, this.estado = 'none', this.vence});

  @override
  User? get currentUser => usuario;

  @override
  String get membershipStatus => estado;

  @override
  DateTime? get expirationDate => vence;

  @override
  String? get perfilActivoId => usuario?.uid;

  @override
  String get perfilActivoNombre => usuario?.displayName ?? 'Usuario';

  @override
  String get perfilActivoEmail => usuario?.email ?? '';

  @override
  String get perfilActivoMembresia => estado;

  @override
  DateTime? get perfilActivoVence => vence;
}

class _FakePaymentVM extends Fake implements PaymentViewModel {
  final Stream<List<Payment>> Function() pagos;
  bool crearOk = true;
  bool eliminarOk = true;
  String? _error;

  final List<Map<String, Object?>> creados = [];
  final List<String> eliminados = [];
  int suscripciones = 0;

  _FakePaymentVM({Stream<List<Payment>> Function()? pagos})
    : pagos = pagos ?? (() => Stream.value(const []));

  @override
  String? get error => _error;

  @override
  Stream<List<Payment>> getUserPayments(String userId) {
    suscripciones++;
    return pagos();
  }

  @override
  Future<bool> createPayment({
    required String userId,
    required String userName,
    required String userEmail,
    required PaymentType type,
    required double amount,
    required String plan,
    String? enrollmentPlan,
    required DateTime paymentDate,
    File? receiptFile,
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    creados.add({
      'userId': userId,
      'userName': userName,
      'userEmail': userEmail,
      'type': type,
      'amount': amount,
      'plan': plan,
      'enrollmentPlan': enrollmentPlan,
      'receiptBytes': receiptBytes,
      'receiptFileName': receiptFileName,
    });
    if (!crearOk) _error = 'Exception: Error al crear pago: Exception: boom';
    return crearOk;
  }

  @override
  Future<bool> deleteFailedPayment(String paymentId) async {
    eliminados.add(paymentId);
    if (!eliminarOk) _error = 'Exception: Error al eliminar pago: sin permisos';
    return eliminarOk;
  }
}

class _FakePlanVM extends Fake implements PlanViewModel {
  @override
  Stream<List<Plan>> getActivePlans() => Stream.value([
    Plan(
      id: 'ilimitado',
      name: 'Plan Ilimitado',
      price: 45000,
      durationDays: 30,
      description: '',
      createdAt: DateTime(2026, 1, 1),
    ),
  ]);

  @override
  Future<double?> getRegistrationPrice() async => 25000;
}

final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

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

void _vista(WidgetTester tester, {double alto = 812}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(375, alto);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Monta la pestaña igual que la app: dentro de un Scaffold con barra
/// inferior que se extiende por detrás (`extendBody`).
Future<void> _montar(
  WidgetTester tester, {
  required _FakeAuth auth,
  _FakePaymentVM? pagos,
  double alturaBarra = 0,
  double textScale = 1,
}) async {
  _vista(tester);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<AuthViewModel>.value(value: auth),
        Provider<PaymentViewModel>.value(value: pagos ?? _FakePaymentVM()),
        Provider<PlanViewModel>.value(value: _FakePlanVM()),
      ],
      child: MaterialApp(
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(textScale),
              padding: mq.padding.copyWith(bottom: alturaBarra),
            ),
            child: child!,
          );
        },
        home: const PagosPage(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

DateTime _en(int dias) => DateTime.now().add(Duration(days: dias, hours: 1));

void main() {
  setUpAll(() async {
    // Los view models falsos no son ChangeNotifier reales: se inyectan con
    // Provider.value y se desactiva el chequeo de tipos "Listenable".
    Provider.debugCheckInvalidValueType = null;
    await cargarFuentesReales();
  });

  testWidgets('sin sesión: mensaje y encabezado', (tester) async {
    await _montar(tester, auth: _FakeAuth());
    expect(find.text('PAGOS'), findsOneWidget);
    expect(find.text('Tu membresía y tus pagos'), findsOneWidget);
    expect(
      find.text('Debes iniciar sesión para ver tus pagos'),
      findsOneWidget,
    );
  });

  testWidgets('fondo oscuro de pantalla completa y sin AppBar', (tester) async {
    await _montar(tester, auth: _FakeAuth(usuario: _FakeUser()));
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, DashColors.bg);
    expect(scaffold.appBar, isNull);
  });

  group('según la membresía', () {
    testWidgets('sin matrícula: aviso y botón Matricularse que abre la hoja', (
      tester,
    ) async {
      await _montar(tester, auth: _FakeAuth(usuario: _FakeUser()));

      expect(
        find.text('Aún no te has matriculado en el gimnasio'),
        findsOneWidget,
      );
      expect(find.text('MATRICULARSE'), findsOneWidget);
      // Webpay no existe todavía: nada que no funcione.
      expect(find.text('PAGAR CON WEBPAY'), findsNothing);
      expect(find.textContaining('Transbank'), findsNothing);

      await tester.tap(find.text('MATRICULARSE'));
      await tester.pumpAndSettle();
      expect(find.byType(PaymentReceiptModal), findsOneWidget);
      final modal = tester.widget<PaymentReceiptModal>(
        find.byType(PaymentReceiptModal),
      );
      expect(modal.tipo, PaymentType.enrollment);
    });

    testWidgets(
      'activa con días por delante: Membresía vigente deshabilitado',
      (tester) async {
        await _montar(
          tester,
          auth: _FakeAuth(
            usuario: _FakeUser(),
            estado: 'active',
            vence: _en(18),
          ),
        );

        expect(find.text('18'), findsOneWidget);
        expect(find.text('ACTIVA'), findsOneWidget);
        expect(find.text('MEMBRESÍA VIGENTE'), findsOneWidget);

        await tester.tap(find.text('MEMBRESÍA VIGENTE'));
        await tester.pumpAndSettle();
        expect(find.byType(PaymentReceiptModal), findsNothing);
      },
    );

    testWidgets('vence en 5 días: aviso y sigue sin poder pagar', (
      tester,
    ) async {
      await _montar(
        tester,
        auth: _FakeAuth(usuario: _FakeUser(), estado: 'active', vence: _en(5)),
      );
      expect(find.text('Tu membresía vence en 5 días'), findsOneWidget);
      expect(find.text('MEMBRESÍA VIGENTE'), findsOneWidget);
    });

    testWidgets('vencida: Pagar mensualidad con el monto del último pago', (
      tester,
    ) async {
      await _montar(
        tester,
        auth: _FakeAuth(
          usuario: _FakeUser(),
          estado: 'expired',
          vence: _en(-10),
        ),
        pagos: _FakePaymentVM(
          pagos: () => Stream.value([_pago(amount: 45000)]),
        ),
      );

      expect(find.text('VENCIDA'), findsOneWidget);
      expect(find.text('PAGAR MENSUALIDAD'), findsOneWidget);
      // Monto del último pago aprobado, en la tarjeta de acción y en el historial.
      expect(find.text(r'$45.000'), findsNWidgets(2));

      await tester.tap(find.text('PAGAR MENSUALIDAD'));
      await tester.pumpAndSettle();
      final modal = tester.widget<PaymentReceiptModal>(
        find.byType(PaymentReceiptModal),
      );
      expect(modal.tipo, PaymentType.monthly);
    });

    testWidgets(
      'pending sin fecha de vencimiento deja habilitado Pagar mensualidad '
      '(comportamiento actual que se conserva)',
      (tester) async {
        await _montar(
          tester,
          auth: _FakeAuth(usuario: _FakeUser(), estado: 'pending'),
        );
        expect(find.text('PENDIENTE'), findsOneWidget);
        expect(find.text('PAGAR MENSUALIDAD'), findsOneWidget);
      },
    );
  });

  group('historial', () {
    testWidgets('cargando: spinner', (tester) async {
      final c = StreamController<List<Payment>>();
      addTearDown(c.close);
      await _montar(
        tester,
        auth: _FakeAuth(usuario: _FakeUser()),
        pagos: _FakePaymentVM(pagos: () => c.stream),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('vacío', (tester) async {
      await _montar(tester, auth: _FakeAuth(usuario: _FakeUser()));
      expect(find.text('No tienes pagos registrados'), findsOneWidget);
    });

    testWidgets('error sin el prefijo Exception', (tester) async {
      await _montar(
        tester,
        auth: _FakeAuth(usuario: _FakeUser()),
        pagos: _FakePaymentVM(
          pagos: () => Stream.error(Exception('permission-denied')),
        ),
      );
      expect(
        find.text('Error al cargar pagos: permission-denied'),
        findsOneWidget,
      );
    });

    testWidgets('lista con los distintos estados y montos con separador', (
      tester,
    ) async {
      await _montar(
        tester,
        auth: _FakeAuth(usuario: _FakeUser(), estado: 'active', vence: _en(18)),
        pagos: _FakePaymentVM(
          pagos: () => Stream.value([
            _pago(id: 'a', amount: 45000),
            _pago(
              id: 'b',
              amount: 25000,
              type: PaymentType.enrollment,
              plan: 'Matrícula',
              enrollmentPlan: 'Plan Iniciado',
              status: PaymentStatus.pending,
              fecha: DateTime(2026, 11, 10),
            ),
            _pago(
              id: 'c',
              amount: 35000,
              status: PaymentStatus.rejected,
              motivo: 'Monto incorrecto',
            ),
            _pago(id: 'd', amount: 1250000, status: PaymentStatus.failed),
          ]),
        ),
      );

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PaymentReceiptModal), findsNothing);
      expect(find.text('Historial'.toUpperCase()), findsOneWidget);
      expect(find.text(r'$1.250.000'), findsOneWidget);
      expect(find.text('APROBADO'), findsOneWidget);
      expect(find.text('PENDIENTE'), findsOneWidget);
      expect(find.text('RECHAZADO'), findsOneWidget);
      expect(find.text('CON PROBLEMAS'), findsOneWidget);
      expect(find.text('Motivo: Monto incorrecto'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'el stream de pagos se pide una sola vez aunque se reconstruya',
      (tester) async {
        final pagos = _FakePaymentVM();
        await _montar(
          tester,
          auth: _FakeAuth(usuario: _FakeUser()),
          pagos: pagos,
        );
        await tester.tap(find.text('MATRICULARSE'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(10, 10)); // cierra la hoja
        await tester.pumpAndSettle();
        expect(pagos.suscripciones, 1);
      },
    );
  });

  group('eliminar pago fallido', () {
    Future<_FakePaymentVM> conFallido(WidgetTester tester) async {
      final pagos = _FakePaymentVM(
        pagos: () =>
            Stream.value([_pago(id: 'malo', status: PaymentStatus.failed)]),
      );
      await _montar(
        tester,
        auth: _FakeAuth(usuario: _FakeUser(), estado: 'active', vence: _en(18)),
        pagos: pagos,
      );
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      return pagos;
    }

    testWidgets('confirmar en la hoja elimina y avisa', (tester) async {
      final pagos = await conFallido(tester);

      await tester.tap(find.text('ELIMINAR E INTENTAR NUEVAMENTE'));
      await tester.pumpAndSettle();
      expect(find.text('¿ELIMINAR PAGO FALLIDO?'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(pagos.eliminados, isEmpty);

      await tester.tap(find.text('ELIMINAR'));
      await tester.pumpAndSettle();

      expect(pagos.eliminados, ['malo']);
      expect(
        find.text(
          'Pago eliminado. Puedes intentar subir el comprobante nuevamente.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('cancelar no elimina nada', (tester) async {
      final pagos = await conFallido(tester);

      await tester.tap(find.text('ELIMINAR E INTENTAR NUEVAMENTE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CANCELAR'));
      await tester.pumpAndSettle();

      expect(pagos.eliminados, isEmpty);
      expect(find.textContaining('Pago eliminado'), findsNothing);
    });

    testWidgets('si falla muestra el error sin prefijos técnicos', (
      tester,
    ) async {
      final pagos = await conFallido(tester);
      pagos.eliminarOk = false;

      await tester.tap(find.text('ELIMINAR E INTENTAR NUEVAMENTE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ELIMINAR'));
      await tester.pumpAndSettle();

      expect(
        find.text('Error al eliminar: Error al eliminar pago: sin permisos'),
        findsOneWidget,
      );
    });
  });

  group('enviar comprobante de punta a punta', () {
    // La hoja entrega el comprobante desde un selector real; aquí se
    // reemplaza el envío para comprobar lo que la pantalla le pasa al
    // ViewModel.
    Future<void> abrirHoja(WidgetTester tester, _FakePaymentVM pagos) async {
      await _montar(
        tester,
        auth: _FakeAuth(usuario: _FakeUser()),
        pagos: pagos,
      );
      await tester.tap(find.text('MATRICULARSE'));
      await tester.pumpAndSettle();
    }

    testWidgets('sin archivo la pantalla rechaza el envío', (tester) async {
      final pagos = _FakePaymentVM();
      await abrirHoja(tester, pagos);

      final modal = tester.widget<PaymentReceiptModal>(
        find.byType(PaymentReceiptModal),
      );
      await modal.onSubmit(
        PagoParaEnviar(
          monto: 70000,
          fecha: DateTime(2026, 12, 21),
          archivo: null,
          bytes: null,
          nombreArchivo: null,
          planId: 'ilimitado',
          nombrePlan: 'Matrícula',
          planMatricula: 'Plan Ilimitado',
        ),
      );
      await tester.pump();

      expect(pagos.creados, isEmpty);
      expect(find.text('Por favor selecciona un comprobante'), findsOneWidget);
    });

    testWidgets('envío correcto: datos al ViewModel y mensaje de éxito', (
      tester,
    ) async {
      final pagos = _FakePaymentVM();
      await abrirHoja(tester, pagos);

      final modal = tester.widget<PaymentReceiptModal>(
        find.byType(PaymentReceiptModal),
      );
      await modal.onSubmit(
        PagoParaEnviar(
          monto: 70000,
          fecha: DateTime(2026, 12, 21),
          archivo: null,
          bytes: _png,
          nombreArchivo: 'm.png',
          planId: 'ilimitado',
          nombrePlan: 'Matrícula',
          planMatricula: 'Plan Ilimitado',
        ),
      );
      await tester.pump();

      expect(pagos.creados, hasLength(1));
      final c = pagos.creados.single;
      expect(c['userId'], 'u1');
      expect(c['userName'], 'Ana Alumna');
      expect(c['userEmail'], 'ana@test.cl');
      expect(c['type'], PaymentType.enrollment);
      expect(c['amount'], 70000);
      expect(c['plan'], 'Matrícula');
      expect(c['enrollmentPlan'], 'Plan Ilimitado');
      expect(c['receiptFileName'], 'm.png');
      expect(
        find.text(
          'Comprobante de Matrícula enviado exitosamente. Espera la aprobación del administrador.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('envío fallido: error limpio sin Exception anidados', (
      tester,
    ) async {
      final pagos = _FakePaymentVM()..crearOk = false;
      await abrirHoja(tester, pagos);

      final modal = tester.widget<PaymentReceiptModal>(
        find.byType(PaymentReceiptModal),
      );
      await modal.onSubmit(
        PagoParaEnviar(
          monto: 70000,
          fecha: DateTime(2026, 12, 21),
          archivo: null,
          bytes: _png,
          nombreArchivo: 'm.png',
          planId: 'ilimitado',
          nombrePlan: 'Matrícula',
          planMatricula: 'Plan Ilimitado',
        ),
      );
      await tester.pump();

      expect(find.text('Error: Error al crear pago: boom'), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
    });

    testWidgets('sin usuario autenticado: Error: Usuario no autenticado', (
      tester,
    ) async {
      final auth = _FakeAuth(usuario: _FakeUser());
      final pagos = _FakePaymentVM();
      await _montar(tester, auth: auth, pagos: pagos);
      await tester.tap(find.text('MATRICULARSE'));
      await tester.pumpAndSettle();

      // Se pierde la sesión entre que se abre la hoja y se envía.
      auth.usuario = null;
      final modal = tester.widget<PaymentReceiptModal>(
        find.byType(PaymentReceiptModal),
      );
      await modal.onSubmit(
        PagoParaEnviar(
          monto: 1,
          fecha: DateTime(2026, 12, 21),
          archivo: null,
          bytes: _png,
          nombreArchivo: 'm.png',
          planId: 'x',
          nombrePlan: 'x',
          planMatricula: null,
        ),
      );
      await tester.pump();

      expect(pagos.creados, isEmpty);
      expect(find.text('Error: Usuario no autenticado'), findsOneWidget);
    });
  });

  group('layout', () {
    testWidgets('375 pt con todos los estados no desborda', (tester) async {
      await _montar(
        tester,
        auth: _FakeAuth(usuario: _FakeUser(), estado: 'active', vence: _en(5)),
        pagos: _FakePaymentVM(
          pagos: () => Stream.value([
            _pago(id: 'a', amount: 1250000, plan: 'Plan Trimestral Ilimitado'),
            _pago(
              id: 'b',
              type: PaymentType.enrollment,
              plan: 'Matrícula',
              enrollmentPlan: 'Plan Iniciado Con Nombre Muy Largo Para Probar',
              status: PaymentStatus.pending,
            ),
            _pago(id: 'c', status: PaymentStatus.rejected, motivo: 'x' * 120),
            _pago(id: 'd', status: PaymentStatus.failed),
          ]),
        ),
      );

      final scroll = find.byType(SingleChildScrollView);
      for (var i = 0; i < 4; i++) {
        await tester.drag(scroll, const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('con texto grande no desborda', (tester) async {
      await _montar(
        tester,
        auth: _FakeAuth(usuario: _FakeUser(), estado: 'active', vence: _en(5)),
        textScale: 1.4,
        pagos: _FakePaymentVM(
          pagos: () => Stream.value([
            _pago(id: 'a'),
            _pago(id: 'd', status: PaymentStatus.failed),
          ]),
        ),
      );
      final scroll = find.byType(SingleChildScrollView);
      for (var i = 0; i < 3; i++) {
        await tester.drag(scroll, const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'deja espacio al final para la barra flotante (padding.bottom + 16)',
      (tester) async {
        await _montar(
          tester,
          auth: _FakeAuth(usuario: _FakeUser()),
          alturaBarra: 96,
        );
        final scroll = tester.widget<SingleChildScrollView>(
          find.byType(SingleChildScrollView),
        );
        expect(scroll.padding, const EdgeInsets.fromLTRB(18, 16, 18, 112));
      },
    );
  });
}
