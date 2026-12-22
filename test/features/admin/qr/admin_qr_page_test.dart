import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_qr_codes_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_perfil_common.dart';

import '../perfil/admin_perfil_test_fonts.dart';

const _todosLosDias = [1, 2, 3, 4, 5, 6, 7];

Future<void> _agregarClase(
  FakeFirebaseFirestore firestore,
  String hora, {
  String tipo = 'Muay Thai',
  List<int> dias = _todosLosDias,
  bool active = true,
  int orden = 0,
}) {
  return firestore.collection('class_schedules').add({
    'time': hora,
    'instructor': 'Francisco Poveda',
    'type': tipo,
    'capacity': 30,
    'daysOfWeek': dias,
    'active': active,
    'displayOrder': orden,
    'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
  });
}

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// La página va sobre una ruta previa para poder probar el botón atrás.
Future<void> _abrir(
  WidgetTester tester,
  FakeFirebaseFirestore firestore,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AdminQRCodesPage(firestore: firestore),
              ),
            ),
            child: const Text('ABRIR'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ABRIR'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await cargarFuentesReales();
  });

  testWidgets('muestra el QR del gimnasio, las acciones y la regla de 20 min', (
    tester,
  ) async {
    _telefono(tester);
    final firestore = FakeFirebaseFirestore();
    await _abrir(tester, firestore);

    expect(find.text('CÓDIGO QR'), findsOneWidget);
    expect(find.text('Check-in del gimnasio'), findsOneWidget);
    expect(find.text('CÓDIGO PERMANENTE'), findsOneWidget);

    // Un solo QR (su contenido, `adminQrPayload`, se verifica en la prueba
    // de lógica: QrImageView no expone `data`).
    expect(find.byType(QrImageView), findsOneWidget);
    // El QR va sobre fondo blanco.
    final caja = tester.widget<Container>(
      find.byKey(const Key('admin_qr_box')),
    );
    expect((caja.decoration as BoxDecoration).color, Colors.white);

    expect(find.text('PANTALLA COMPLETA'), findsOneWidget);
    expect(find.text('IMPRIMIR'), findsOneWidget);
    expect(
      find.textContaining('Hasta 20 minutos después de la clase'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '"Clases de hoy" lista hora y tipo de las clases activas de hoy',
    (tester) async {
      _telefono(tester);
      final firestore = FakeFirebaseFirestore();
      await _agregarClase(firestore, '20:00', orden: 3);
      await _agregarClase(firestore, '07:00', orden: 1);
      await _agregarClase(firestore, '18:30', tipo: 'Boxeo', orden: 2);
      // No se muestran: inactiva y de un día que no es hoy.
      await _agregarClase(firestore, '12:00', active: false, orden: 4);
      await _agregarClase(firestore, '13:00', dias: const [], orden: 5);

      await _abrir(tester, firestore);

      expect(find.text('CLASES DE HOY'), findsOneWidget);
      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('18:30'), findsOneWidget);
      expect(find.text('20:00'), findsOneWidget);
      expect(find.text('Boxeo'), findsOneWidget);
      expect(find.text('12:00'), findsNothing);
      expect(find.text('13:00'), findsNothing);

      // Ordenadas por hora.
      final x07 = tester.getTopLeft(find.text('07:00'));
      final x18 = tester.getTopLeft(find.text('18:30'));
      final x20 = tester.getTopLeft(find.text('20:00'));
      final enOrden =
          (x07.dy < x18.dy || x07.dx < x18.dx) &&
          (x18.dy < x20.dy || x18.dx < x20.dx);
      expect(enOrden, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sin clases hoy no muestra la sección', (tester) async {
    _telefono(tester);
    await _abrir(tester, FakeFirebaseFirestore());

    expect(find.text('CLASES DE HOY'), findsNothing);
    // La regla de 20 minutos se muestra igual.
    expect(
      find.textContaining('Hasta 20 minutos después de la clase'),
      findsOneWidget,
    );
  });

  testWidgets('"Pantalla completa" abre el diálogo blanco con el QR', (
    tester,
  ) async {
    _telefono(tester);
    await _abrir(tester, FakeFirebaseFirestore());

    await tester.tap(find.text('PANTALLA COMPLETA'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    final dialogo = tester.widget<Dialog>(find.byType(Dialog));
    expect(dialogo.backgroundColor, Colors.white);
    expect(find.text('AYUTTHAYA CAMP'), findsOneWidget);
    expect(find.text('CHECK-IN'), findsOneWidget);
    expect(find.text('Escanea para registrar tu asistencia'), findsOneWidget);
    // Dos QR: el de la tarjeta y el del diálogo.
    expect(find.byType(QrImageView), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('CERRAR'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets(
    'el diálogo de pantalla completa no desborda en pantallas bajas',
    (tester) async {
      _telefono(tester, ancho: 320, alto: 480);
      await _abrir(tester, FakeFirebaseFirestore());

      await tester.tap(find.text('PANTALLA COMPLETA'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('"Imprimir" muestra las instrucciones en una hoja inferior', (
    tester,
  ) async {
    _telefono(tester);
    await _abrir(tester, FakeFirebaseFirestore());

    await tester.tap(find.text('IMPRIMIR'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('INSTRUCCIONES DE IMPRESIÓN'), findsOneWidget);
    expect(find.text('Captura de pantalla'), findsOneWidget);
    expect(find.text('Tamaño recomendado'), findsOneWidget);
    expect(find.text('Ubicación'), findsOneWidget);
    expect(find.text('Protección'), findsOneWidget);
    expect(
      find.text('Este QR es permanente y funcionará para todas las clases'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('ENTENDIDO'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('el botón atrás vuelve a la pantalla anterior', (tester) async {
    _telefono(tester);
    await _abrir(tester, FakeFirebaseFirestore());
    expect(find.byType(AdminQRCodesPage), findsOneWidget);

    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminQRCodesPage), findsNothing);
    expect(find.text('ABRIR'), findsOneWidget);
  });

  testWidgets('los botones caben en 320 pt sin overflow', (tester) async {
    _telefono(tester, ancho: 320, alto: 640);
    final firestore = FakeFirebaseFirestore();
    for (var i = 0; i < 8; i++) {
      await _agregarClase(
        firestore,
        '${(7 + i).toString().padLeft(2, '0')}:00',
        orden: i,
      );
    }
    await _abrir(tester, firestore);

    expect(find.byType(AdminFitButton), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
