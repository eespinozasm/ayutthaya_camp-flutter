import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/dashboard/presentation/pages/qr_checkin_page.dart';

import 'qr_test_fonts.dart';

const _qrCheckIn = {'gym': 'Ayutthaya Camp', 'type': 'gym_checkin'};

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Abre el check-in encima de una pantalla de inicio, como en la app, para
/// poder comprobar que "Listo" vuelve a ella.
Future<void> _abrir(
  WidgetTester tester, {
  Future<Map<String, dynamic>?> Function(BuildContext)? scan,
  Future<Map<String, dynamic>> Function()? registrar,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      QRCheckInPage(scan: scan, registrarCheckIn: registrar),
                ),
              ),
              child: const Text('INICIO'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('INICIO'));
  await tester.pumpAndSettle();
}

Future<void> _escanear(WidgetTester tester) async {
  await tester.tap(find.text('ESCANEAR CÓDIGO QR'));
  await tester.pumpAndSettle();
}

Map<String, dynamic> _resultado(String accion, {bool ok = true}) => {
  'success': ok,
  'action': accion,
  'message': 'Mensaje de $accion',
  'classTime': '19:00',
  'classType': 'Muay Thai',
};

void main() {
  setUpAll(cargarFuentesReales);

  group('pantalla', () {
    testWidgets('encabezado, héroe, reglas y botón principal', (tester) async {
      _telefono(tester, alto: 900);
      await _abrir(tester);

      expect(find.byType(AppBar), findsNothing);
      expect(find.text('CHECK-IN'), findsOneWidget);
      expect(find.text('Registra tu asistencia'), findsOneWidget);
      expect(find.text('ESCANEA EL QR DEL GIMNASIO'), findsOneWidget);
      expect(find.text('0–20 MIN'), findsOneWidget);
      expect(find.text('+20 MIN'), findsOneWidget);
      expect(find.text('ESCANEAR CÓDIGO QR'), findsOneWidget);
      // El texto corrido de antes ya no está.
      expect(find.text('Cómo funciona'), findsNothing);
      expect(find.text('Ventana de 20 minutos'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('el botón atrás vuelve a la pantalla anterior', (tester) async {
      _telefono(tester);
      await _abrir(tester);

      await tester.tap(find.byTooltip('Volver'));
      await tester.pumpAndSettle();
      expect(find.text('CHECK-IN'), findsNothing);
      expect(find.text('INICIO'), findsOneWidget);
    });

    for (final ancho in [320.0, 375.0]) {
      testWidgets('sin overflow a $ancho pt (se desplaza si no cabe)', (
        tester,
      ) async {
        _telefono(tester, ancho: ancho, alto: 568);
        await _abrir(tester);
        expect(tester.takeException(), isNull);
        // El botón sigue alcanzable deslizando.
        await tester.scrollUntilVisible(
          find.text('ESCANEAR CÓDIGO QR'),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('ESCANEAR CÓDIGO QR'), findsOneWidget);
      });
    }
  });

  group('escaneo', () {
    testWidgets('si se cierra el escáner sin leer nada no pasa nada', (
      tester,
    ) async {
      _telefono(tester);
      var registros = 0;
      await _abrir(
        tester,
        scan: (_) async => null,
        registrar: () async {
          registros++;
          return _resultado('marked_attended');
        },
      );
      await _escanear(tester);

      expect(registros, 0);
      expect(find.text('ERROR'), findsNothing);
      expect(find.text('LISTO'), findsNothing);
    });

    testWidgets('QR de otro tipo: hoja de error y no registra', (tester) async {
      _telefono(tester);
      var registros = 0;
      await _abrir(
        tester,
        scan: (_) async => {'gym': 'Ayutthaya Camp', 'type': 'quick_booking'},
        registrar: () async {
          registros++;
          return _resultado('marked_attended');
        },
      );
      await _escanear(tester);

      expect(registros, 0);
      expect(find.text('ERROR'), findsOneWidget);
      expect(
        find.text('Este código QR no es válido para check-in de asistencia'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);

      // Cerrar solo cierra la hoja; sigue en el check-in.
      await tester.tap(find.text('CERRAR'));
      await tester.pumpAndSettle();
      expect(find.text('ERROR'), findsNothing);
      expect(find.text('CHECK-IN'), findsOneWidget);
    });

    testWidgets('acepta también el tipo antiguo attendance_checkin', (
      tester,
    ) async {
      _telefono(tester);
      var registros = 0;
      await _abrir(
        tester,
        scan: (_) async => {
          'gym': 'Ayutthaya Camp',
          'type': 'attendance_checkin',
        },
        registrar: () async {
          registros++;
          return _resultado('marked_attended');
        },
      );
      await _escanear(tester);
      expect(registros, 1);
    });
  });

  group('resultado del registro', () {
    final esperados = <String, String>{
      'marked_attended': 'ASISTENCIA REGISTRADA',
      'created_and_attended': 'ASISTENCIA REGISTRADA',
      'already_attended': 'YA REGISTRADO',
      'marked_no_show': 'NO ASISTENCIA REGISTRADA',
      'created_no_show': 'NO ASISTENCIA REGISTRADA',
      'already_no_show': 'YA MARCADA COMO NO ASISTIDA',
      'booked_next_class': 'AGENDADO EN SIGUIENTE CLASE',
      'already_booked_next': 'YA AGENDADO',
      'pending_approval': 'ÉXITO',
    };

    esperados.forEach((accion, titulo) {
      testWidgets('$accion muestra "$titulo" en una hoja inferior', (
        tester,
      ) async {
        _telefono(tester);
        await _abrir(
          tester,
          scan: (_) async => _qrCheckIn,
          registrar: () async => _resultado(accion),
        );
        await _escanear(tester);

        expect(find.text(titulo), findsOneWidget);
        expect(find.text('Mensaje de $accion'), findsOneWidget);
        expect(find.text('19:00'), findsOneWidget);
        expect(find.text('MUAY THAI'), findsOneWidget);
        expect(find.text('LISTO'), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('Listo cierra la hoja y vuelve al inicio', (tester) async {
      _telefono(tester);
      await _abrir(
        tester,
        scan: (_) async => _qrCheckIn,
        registrar: () async => _resultado('marked_attended'),
      );
      await _escanear(tester);

      await tester.tap(find.text('LISTO'));
      await tester.pumpAndSettle();

      expect(find.text('ASISTENCIA REGISTRADA'), findsNothing);
      expect(find.text('CHECK-IN'), findsNothing);
      expect(find.text('INICIO'), findsOneWidget);
    });

    testWidgets('la hoja de éxito no se cierra tocando fuera', (tester) async {
      _telefono(tester);
      await _abrir(
        tester,
        scan: (_) async => _qrCheckIn,
        registrar: () async => _resultado('marked_attended'),
      );
      await _escanear(tester);

      await tester.tapAt(const Offset(187, 20));
      await tester.pumpAndSettle();
      expect(find.text('ASISTENCIA REGISTRADA'), findsOneWidget);
    });

    testWidgets('resultado no exitoso: hoja de error con el mensaje', (
      tester,
    ) async {
      _telefono(tester);
      await _abrir(
        tester,
        scan: (_) async => _qrCheckIn,
        registrar: () async => {
          'success': false,
          'action': 'no_active_class',
          'message': 'No tenías reserva para esa clase',
        },
      );
      await _escanear(tester);

      expect(find.text('ERROR'), findsOneWidget);
      expect(find.text('No tenías reserva para esa clase'), findsOneWidget);
      expect(find.text('LISTO'), findsNothing);

      await tester.tap(find.text('CERRAR'));
      await tester.pumpAndSettle();
      // Cerrar el error deja al alumno en el check-in.
      expect(find.text('CHECK-IN'), findsOneWidget);
    });

    testWidgets('sin mensaje usa "Error desconocido"', (tester) async {
      _telefono(tester);
      await _abrir(
        tester,
        scan: (_) async => _qrCheckIn,
        registrar: () async => {'success': false},
      );
      await _escanear(tester);
      expect(find.text('Error desconocido'), findsOneWidget);
    });

    testWidgets('si el registro lanza una excepción, la muestra', (
      tester,
    ) async {
      _telefono(tester);
      await _abrir(
        tester,
        scan: (_) async => _qrCheckIn,
        registrar: () async => throw Exception('sin conexión'),
      );
      await _escanear(tester);

      expect(
        find.text('Error al procesar check-in: Exception: sin conexión'),
        findsOneWidget,
      );
      // El botón vuelve a estar disponible.
      await tester.tap(find.text('CERRAR'));
      await tester.pumpAndSettle();
      expect(find.text('ESCANEAR CÓDIGO QR'), findsOneWidget);
    });

    testWidgets('mientras procesa el botón muestra spinner y no responde', (
      tester,
    ) async {
      _telefono(tester);
      final espera = Completer<Map<String, dynamic>>();
      var registros = 0;
      await _abrir(
        tester,
        scan: (_) async => _qrCheckIn,
        registrar: () {
          registros++;
          return espera.future;
        },
      );

      await tester.tap(find.text('ESCANEAR CÓDIGO QR'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('ESCANEAR CÓDIGO QR'), findsNothing);

      // Un segundo toque sobre el botón no inicia otro registro.
      await tester.tap(find.byType(CircularProgressIndicator));
      await tester.pump();
      expect(registros, 1);

      espera.complete(_resultado('marked_attended'));
      await tester.pumpAndSettle();
      expect(find.text('ASISTENCIA REGISTRADA'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });
}
