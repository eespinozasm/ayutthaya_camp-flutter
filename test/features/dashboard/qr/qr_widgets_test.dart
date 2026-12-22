import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/misclases_sheet_body.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/qr_widgets.dart';

import 'qr_test_fonts.dart';

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget child, {bool scroll = true}) => MaterialApp(
  home: Scaffold(
    backgroundColor: const Color(0xFF0F0F0F),
    body: scroll
        ? SingleChildScrollView(padding: const EdgeInsets.all(18), child: child)
        : child,
  ),
);

void main() {
  setUpAll(cargarFuentesReales);

  group('pantalla de check-in', () {
    testWidgets('héroe con título y las dos reglas resumidas', (tester) async {
      _telefono(tester, alto: 900);
      await tester.pumpWidget(
        _app(const Column(children: [QrCheckInHero(), QrRules()])),
      );

      expect(find.text('ESCANEA EL QR DEL GIMNASIO'), findsOneWidget);
      expect(find.byIcon(Icons.qr_code_scanner_rounded), findsOneWidget);
      expect(find.textContaining('Apunta la cámara al código'), findsOneWidget);

      expect(find.text('0–20 MIN'), findsOneWidget);
      expect(find.text('Asistencia registrada'), findsOneWidget);
      expect(find.text('+20 MIN'), findsOneWidget);
      expect(find.text('Se toma como no asistida'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('encabezado: título, subtítulo y botón atrás', (tester) async {
      _telefono(tester);
      var atras = 0;
      await tester.pumpWidget(
        _app(QrCheckInHeader(onBack: () => atras++), scroll: false),
      );

      expect(find.text('CHECK-IN'), findsOneWidget);
      expect(find.text('Registra tu asistencia'), findsOneWidget);
      await tester.tap(find.byType(DashRoundButton));
      expect(atras, 1);
    });
  });

  group('cuerpo de las hojas', () {
    testWidgets('resultado: icono de estado, título, mensaje, clase y Listo', (
      tester,
    ) async {
      _telefono(tester);
      var cerradas = 0;
      await tester.pumpWidget(
        _app(
          QrResultSheetBody(
            result: const {
              'success': true,
              'action': 'marked_attended',
              'message': 'Tu asistencia fue registrada',
              'classTime': '19:00',
              'classType': 'Muay Thai',
            },
            onClose: () => cerradas++,
          ),
        ),
      );

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.text('ASISTENCIA REGISTRADA'), findsOneWidget);
      expect(find.text('Tu asistencia fue registrada'), findsOneWidget);
      expect(find.text('19:00'), findsOneWidget);
      expect(find.text('MUAY THAI'), findsOneWidget);
      expect(find.text('LISTO'), findsOneWidget);

      await tester.tap(find.text('LISTO'));
      expect(cerradas, 1);
    });

    testWidgets('la hora de la clase se normaliza a 24 h con cero', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          QrResultSheetBody(
            result: const {
              'action': 'booked_next_class',
              'message': 'Agendado',
              'classTime': '7:00',
              'classType': 'Muay Thai',
            },
            onClose: () {},
          ),
        ),
      );
      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('AGENDADO EN SIGUIENTE CLASE'), findsOneWidget);
    });

    testWidgets('sin clase no hay bloque de hora y tipo', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          QrResultSheetBody(
            result: const {'action': null, 'message': 'Todo listo'},
            onClose: () {},
          ),
        ),
      );
      expect(find.text('ÉXITO'), findsOneWidget);
      expect(find.byType(QrClassChip), findsNothing);
    });

    testWidgets('no asistencia: icono de cruz y bloque de clase en rojo', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          QrResultSheetBody(
            result: const {
              'action': 'marked_no_show',
              'message': 'Marcada como no asistida',
              'classTime': '19:00',
              'classType': 'Muay Thai',
            },
            onClose: () {},
          ),
        ),
      );
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(find.text('NO ASISTENCIA REGISTRADA'), findsOneWidget);
      final chip = tester.widget<QrClassChip>(find.byType(QrClassChip));
      expect(chip.noShow, isTrue);
    });

    testWidgets('error: título Error, mensaje y Cerrar', (tester) async {
      _telefono(tester);
      var cerradas = 0;
      await tester.pumpWidget(
        _app(
          QrErrorSheetBody(
            message: 'Algo salió mal',
            onClose: () => cerradas++,
          ),
        ),
      );
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(find.text('ERROR'), findsOneWidget);
      expect(find.text('Algo salió mal'), findsOneWidget);
      await tester.tap(find.text('CERRAR'));
      expect(cerradas, 1);
    });

    testWidgets('QR inválido: mensaje y las dos acciones', (tester) async {
      _telefono(tester);
      var reintentos = 0;
      var cancelaciones = 0;
      await tester.pumpWidget(
        _app(
          QrInvalidSheetBody(
            message: 'Código QR no reconocido',
            onRetry: () => reintentos++,
            onCancel: () => cancelaciones++,
          ),
        ),
      );
      expect(find.text('QR INVÁLIDO'), findsOneWidget);
      expect(find.text('Código QR no reconocido'), findsOneWidget);

      await tester.tap(find.text('INTENTAR DE NUEVO'));
      await tester.tap(find.text('CANCELAR'));
      expect(reintentos, 1);
      expect(cancelaciones, 1);
    });

    testWidgets('títulos largos no desbordan a 320 pt', (tester) async {
      _telefono(tester, ancho: 320, alto: 700);
      await tester.pumpWidget(
        _app(
          const MisClasesSheetBody(
            icon: Icons.info_outline_rounded,
            tone: Colors.orange,
            title: 'Ya Marcada Como No Asistida',
            message:
                'Esta clase de Muay Thai Avanzado (19:00) ya está marcada como no asistida',
            extra: QrClassChip(
              hora: '19:00',
              tipo: 'Muay Thai Avanzado Competición',
              noShow: true,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('escáner', () {
    testWidgets('botón de vidrio: tooltip y toque', (tester) async {
      _telefono(tester);
      var toques = 0;
      await tester.pumpWidget(
        _app(
          QrGlassButton(
            icon: Icons.flash_off_rounded,
            tooltip: 'Encender flash',
            onTap: () => toques++,
          ),
        ),
      );
      expect(find.byTooltip('Encender flash'), findsOneWidget);
      await tester.tap(find.byType(QrGlassButton));
      expect(toques, 1);
    });

    testWidgets('botón activo se tiñe de naranja', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          QrGlassButton(
            icon: Icons.flash_on_rounded,
            tooltip: 'Apagar flash',
            active: true,
            onTap: () {},
          ),
        ),
      );
      final icono = tester.widget<Icon>(find.byIcon(Icons.flash_on_rounded));
      expect(icono.color, DashColors.orange);
    });

    testWidgets('el marco muestra la línea solo mientras no procesa', (
      tester,
    ) async {
      _telefono(tester);
      final controller = AnimationController(
        vsync: tester,
        duration: const Duration(seconds: 2),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _app(
          QrScannerFrame(scanLine: controller, showLine: true),
          scroll: false,
        ),
      );
      expect(find.byKey(const ValueKey('qr_scan_line')), findsOneWidget);
      // Solo se pintan las esquinas del marco.
      expect(
        tester.getSize(find.byType(QrScannerFrame)),
        const Size(QrScannerFrame.size, QrScannerFrame.size),
      );

      await tester.pumpWidget(
        _app(
          QrScannerFrame(scanLine: controller, showLine: false),
          scroll: false,
        ),
      );
      expect(find.byKey(const ValueKey('qr_scan_line')), findsNothing);
    });

    testWidgets('la línea sube y baja dentro del marco', (tester) async {
      _telefono(tester);
      final controller = AnimationController(
        vsync: tester,
        duration: const Duration(seconds: 2),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _app(
          Center(child: QrScannerFrame(scanLine: controller, showLine: true)),
          scroll: false,
        ),
      );
      final marco = tester.getRect(find.byType(QrScannerFrame));
      final linea = find.byKey(const ValueKey('qr_scan_line'));

      controller.value = 0;
      await tester.pump();
      final arriba = tester.getCenter(linea).dy;
      controller.value = 1;
      await tester.pump();
      final abajo = tester.getCenter(linea).dy;

      expect(arriba, lessThan(marco.center.dy));
      expect(abajo, greaterThan(marco.center.dy));
      expect(arriba, greaterThan(marco.top));
      expect(abajo, lessThan(marco.bottom));
    });

    testWidgets('pastilla con la indicación y spinner al procesar', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(_app(const QrHintPill()));
      expect(find.text('Apunta al QR del gimnasio'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.pumpWidget(_app(const QrHintPill(processing: true)));
      expect(find.text('Apunta al QR del gimnasio'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });
}
