import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:ayutthaya_camp/features/dashboard/presentation/pages/qr_scanner_page.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/qr_widgets.dart';

import 'qr_test_fonts.dart';

/// Cámara falsa: permite emitir lecturas de QR a mano y cuenta lo que la
/// pantalla le pide (linterna y cambio de cámara).
class _FakeScannerPlatform extends MobileScannerPlatform {
  final _barcodes = StreamController<BarcodeCapture?>.broadcast();
  final _torch = StreamController<TorchState>.broadcast();
  final _zoom = StreamController<double>.broadcast();

  int arranques = 0;
  int linternas = 0;

  @override
  Stream<BarcodeCapture?> get barcodesStream => _barcodes.stream;

  @override
  Stream<TorchState> get torchStateStream => _torch.stream;

  @override
  Stream<double> get zoomScaleStateStream => _zoom.stream;

  @override
  Widget buildCameraView() => const ColoredBox(color: Colors.black);

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    arranques++;
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.off,
      size: Size(640, 480),
      numberOfCameras: 2,
    );
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> toggleTorch() async {
    linternas++;
  }

  @override
  Future<void> updateScanWindow(Rect? window) async {}

  @override
  Future<void> dispose() async {}

  /// Simula que la cámara leyó [contenido].
  void leer(String contenido) {
    _barcodes.add(BarcodeCapture(barcodes: [Barcode(rawValue: contenido)]));
  }
}

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// La línea del escáner anima sin parar: `pumpAndSettle` nunca terminaría.
Future<void> _avanzar(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

const _checkIn = {'gym': 'Ayutthaya Camp', 'type': 'gym_checkin'};

/// Abre el escáner encima de una pantalla de inicio y guarda en [resultado]
/// lo que devuelve al cerrarse.
Future<_FakeScannerPlatform> _abrir(
  WidgetTester tester,
  List<Object?> resultado,
) async {
  final camara = _FakeScannerPlatform();
  MobileScannerPlatform.instance = camara;

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                final r = await Navigator.of(context)
                    .push<Map<String, dynamic>>(
                      MaterialPageRoute(builder: (_) => const QRScannerPage()),
                    );
                resultado.add(r);
              },
              child: const Text('INICIO'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('INICIO'));
  await _avanzar(tester);
  return camara;
}

void main() {
  late MobileScannerPlatform original;

  setUpAll(() async {
    original = MobileScannerPlatform.instance;
    await cargarFuentesReales();
  });

  tearDownAll(() => MobileScannerPlatform.instance = original);

  testWidgets('pantalla completa sin AppBar: botones, marco e indicación', (
    tester,
  ) async {
    _telefono(tester);
    await _abrir(tester, []);

    expect(find.byType(AppBar), findsNothing);
    expect(find.byTooltip('Cerrar'), findsOneWidget);
    expect(find.byTooltip('Encender flash'), findsOneWidget);
    expect(find.byTooltip('Cambiar cámara'), findsOneWidget);
    expect(find.byType(QrScannerFrame), findsOneWidget);
    expect(find.byKey(const ValueKey('qr_scan_line')), findsOneWidget);
    expect(find.text('Apunta al QR del gimnasio'), findsOneWidget);
    // Los textos del diseño anterior ya no están.
    expect(find.text('Escanear QR'), findsNothing);
    expect(find.textContaining('Coloca el código QR'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el marco queda centrado y los botones en la parte superior', (
    tester,
  ) async {
    _telefono(tester);
    await _abrir(tester, []);

    final marco = tester.getCenter(find.byType(QrScannerFrame));
    expect(marco.dx, 187.5);
    expect(marco.dy, closeTo(406, 1));
    expect(tester.getTopLeft(find.byTooltip('Cerrar')).dy, lessThan(80));
  });

  testWidgets('la linterna cambia de tooltip y pide encender la cámara', (
    tester,
  ) async {
    _telefono(tester);
    final camara = await _abrir(tester, []);

    await tester.tap(find.byTooltip('Encender flash'));
    await _avanzar(tester);
    expect(find.byTooltip('Apagar flash'), findsOneWidget);
    expect(find.byIcon(Icons.flash_on_rounded), findsOneWidget);
    expect(camara.linternas, 1);

    await tester.tap(find.byTooltip('Apagar flash'));
    await _avanzar(tester);
    expect(find.byTooltip('Encender flash'), findsOneWidget);
    expect(camara.linternas, 2);
  });

  testWidgets('cambiar cámara reinicia la cámara', (tester) async {
    _telefono(tester);
    final camara = await _abrir(tester, []);
    final antes = camara.arranques;

    await tester.tap(find.byTooltip('Cambiar cámara'));
    await _avanzar(tester);
    expect(camara.arranques, greaterThan(antes));
    expect(tester.takeException(), isNull);
  });

  testWidgets('el botón cerrar vuelve sin resultado', (tester) async {
    _telefono(tester);
    final resultado = <Object?>[];
    await _abrir(tester, resultado);

    await tester.tap(find.byTooltip('Cerrar'));
    await _avanzar(tester);

    expect(find.byType(QrScannerFrame), findsNothing);
    expect(resultado, [null]);
  });

  testWidgets('un QR del gimnasio se devuelve y cierra el escáner', (
    tester,
  ) async {
    _telefono(tester);
    final resultado = <Object?>[];
    final camara = await _abrir(tester, resultado);

    camara.leer(jsonEncode(_checkIn));
    await _avanzar(tester);

    expect(find.byType(QrScannerFrame), findsNothing);
    expect(resultado, hasLength(1));
    expect((resultado.single as Map)['type'], 'gym_checkin');
  });

  group('QR inválido', () {
    testWidgets('abre una hoja con el mensaje y oculta la línea', (
      tester,
    ) async {
      _telefono(tester);
      final camara = await _abrir(tester, []);

      camara.leer('hola');
      await _avanzar(tester);

      expect(find.text('QR INVÁLIDO'), findsOneWidget);
      expect(find.text('Código QR no reconocido'), findsOneWidget);
      expect(find.text('INTENTAR DE NUEVO'), findsOneWidget);
      expect(find.text('CANCELAR'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      // Mientras procesa no se dibuja la línea y la pastilla muestra spinner.
      expect(find.byKey(const ValueKey('qr_scan_line')), findsNothing);
    });

    testWidgets('mensajes según el motivo', (tester) async {
      _telefono(tester);
      final camara = await _abrir(tester, []);

      camara.leer(jsonEncode({'gym': 'Otro', 'type': 'gym_checkin'}));
      await _avanzar(tester);
      expect(
        find.text('Este código QR no es válido para Ayutthaya Camp'),
        findsOneWidget,
      );
    });

    testWidgets('Intentar de nuevo reactiva el escáner', (tester) async {
      _telefono(tester);
      final resultado = <Object?>[];
      final camara = await _abrir(tester, resultado);

      camara.leer(jsonEncode({'gym': 'Ayutthaya Camp', 'type': 'otro'}));
      await _avanzar(tester);
      expect(find.text('Tipo de código QR no reconocido'), findsOneWidget);

      await tester.tap(find.text('INTENTAR DE NUEVO'));
      await _avanzar(tester);

      // Sigue en el escáner, con la línea de vuelta.
      expect(find.text('QR INVÁLIDO'), findsNothing);
      expect(find.byType(QrScannerFrame), findsOneWidget);
      expect(find.byKey(const ValueKey('qr_scan_line')), findsOneWidget);
      expect(resultado, isEmpty);

      // Y acepta una lectura buena.
      camara.leer(jsonEncode(_checkIn));
      await _avanzar(tester);
      expect(resultado, hasLength(1));
      expect((resultado.single as Map)['type'], 'gym_checkin');
    });

    testWidgets('Cancelar cierra también el escáner', (tester) async {
      _telefono(tester);
      final resultado = <Object?>[];
      final camara = await _abrir(tester, resultado);

      camara.leer('basura');
      await _avanzar(tester);
      await tester.tap(find.text('CANCELAR'));
      await _avanzar(tester);

      expect(find.byType(QrScannerFrame), findsNothing);
      expect(find.text('QR INVÁLIDO'), findsNothing);
      expect(resultado, [null]);
    });

    testWidgets('cerrar la hoja deslizándola también reactiva el escáner', (
      tester,
    ) async {
      _telefono(tester);
      final camara = await _abrir(tester, []);

      camara.leer('basura');
      await _avanzar(tester);
      await tester.tapAt(const Offset(187, 20));
      await _avanzar(tester);

      expect(find.text('QR INVÁLIDO'), findsNothing);
      expect(find.byKey(const ValueKey('qr_scan_line')), findsOneWidget);
    });

    testWidgets('lecturas repetidas mientras la hoja está abierta se ignoran', (
      tester,
    ) async {
      _telefono(tester);
      final camara = await _abrir(tester, []);

      camara.leer('basura');
      await _avanzar(tester);
      camara.leer('basura');
      camara.leer('otra');
      await _avanzar(tester);

      expect(find.text('QR INVÁLIDO'), findsOneWidget);
    });
  });

  for (final ancho in [320.0, 375.0]) {
    testWidgets('sin overflow a $ancho pt, con y sin hoja', (tester) async {
      _telefono(tester, ancho: ancho, alto: 640);
      final camara = await _abrir(tester, []);
      expect(tester.takeException(), isNull);

      camara.leer('basura');
      await _avanzar(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
