import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_create_admin_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_create_widgets.dart';

import '../perfil/admin_perfil_test_fonts.dart';

class _FnError extends FirebaseFunctionsException {
  _FnError(String code, String message) : super(code: code, message: message);
}

/// Llamada de creación de prueba: registra los argumentos y responde lo que
/// el test decida.
class _Backend {
  final llamadas = <Map<String, String>>[];
  Completer<String>? pendiente;
  Object? falla;
  String password = 'K7mQ2xP4vRzs';

  Future<String> call({
    required String nombre,
    required String apellido,
    required String email,
    required String schoolId,
  }) async {
    llamadas.add({
      'nombre': nombre,
      'apellido': apellido,
      'email': email,
      'schoolId': schoolId,
    });
    if (falla != null) throw falla!;
    if (pendiente != null) return pendiente!.future;
    return password;
  }
}

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<FakeFirebaseFirestore> _escuelas([
  List<Map<String, dynamic>> docs = const [
    {'name': 'Ayutthaya Camp · Santiago'},
    {'nombre': 'Sede Providencia'},
  ],
]) async {
  final firestore = FakeFirebaseFirestore();
  for (var i = 0; i < docs.length; i++) {
    await firestore.collection('schools').doc('s${i + 1}').set(docs[i]);
  }
  return firestore;
}

Future<void> _abrir(
  WidgetTester tester,
  FakeFirebaseFirestore firestore,
  _Backend backend,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: AdminCreateAdminPage(
        firestore: firestore,
        crearAdmin: backend.call,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _llenar(
  WidgetTester tester, {
  String nombre = '  Camila ',
  String apellido = 'Rojas',
  String email = ' Camila.Rojas@Gmail.com ',
}) async {
  await tester.enterText(find.byType(TextFormField).at(0), nombre);
  await tester.enterText(find.byType(TextFormField).at(1), apellido);
  await tester.enterText(find.byType(TextFormField).at(2), email);
  await tester.pump();
}

Finder get _botonCrear => find.text('CREAR ADMINISTRADOR');

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await cargarFuentesReales();
  });

  testWidgets('muestra el formulario con las escuelas cargadas', (
    tester,
  ) async {
    _telefono(tester);
    await _abrir(tester, await _escuelas(), _Backend());

    expect(find.text('CREAR ADMIN'), findsOneWidget);
    expect(find.text('Nueva cuenta de administrador'), findsOneWidget);
    expect(
      find.textContaining('Se generará una contraseña temporal'),
      findsOneWidget,
    );
    expect(find.text('NOMBRE'), findsOneWidget);
    expect(find.text('APELLIDO'), findsOneWidget);
    expect(find.text('CORREO'), findsOneWidget);
    expect(find.text('ESCUELA'), findsOneWidget);
    // La primera escuela queda seleccionada.
    expect(find.text('Ayutthaya Camp · Santiago'), findsOneWidget);
    expect(_botonCrear, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el selector lista las escuelas de la colección schools', (
    tester,
  ) async {
    _telefono(tester);
    await _abrir(tester, await _escuelas(), _Backend());

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();

    expect(find.text('Sede Providencia'), findsOneWidget);
    await tester.tap(find.text('Sede Providencia').last);
    await tester.pumpAndSettle();
    expect(find.text('Sede Providencia'), findsOneWidget);
    expect(find.text('Ayutthaya Camp · Santiago'), findsNothing);
  });

  testWidgets('con el formulario vacío valida y no llama al backend', (
    tester,
  ) async {
    _telefono(tester);
    final backend = _Backend();
    await _abrir(tester, await _escuelas(), backend);

    await tester.tap(_botonCrear);
    await tester.pumpAndSettle();

    expect(find.text('Campo requerido'), findsNWidgets(2));
    expect(find.text('Ingresa tu correo'), findsOneWidget);
    expect(backend.llamadas, isEmpty);
  });

  testWidgets('correo inválido muestra el error de formato', (tester) async {
    _telefono(tester);
    final backend = _Backend();
    await _abrir(tester, await _escuelas(), backend);

    await _llenar(tester, email: 'no-es-un-correo');
    await tester.tap(_botonCrear);
    await tester.pumpAndSettle();

    expect(find.text('Ingresa un correo válido'), findsOneWidget);
    expect(backend.llamadas, isEmpty);
  });

  testWidgets('sin escuelas pide seleccionar una y no llama al backend', (
    tester,
  ) async {
    _telefono(tester);
    final backend = _Backend();
    await _abrir(tester, await _escuelas(const []), backend);

    await _llenar(tester);
    await tester.tap(_botonCrear);
    await tester.pumpAndSettle();

    expect(find.text('Selecciona una escuela'), findsWidgets);
    expect(backend.llamadas, isEmpty);
  });

  testWidgets(
    'crear llama al backend con datos normalizados y muestra la hoja',
    (tester) async {
      _telefono(tester);
      final backend = _Backend();
      await _abrir(tester, await _escuelas(), backend);

      await _llenar(tester);
      await tester.tap(_botonCrear);
      await tester.pumpAndSettle();

      expect(backend.llamadas, [
        {
          'nombre': 'Camila',
          'apellido': 'Rojas',
          'email': 'camila.rojas@gmail.com',
          'schoolId': 's1',
        },
      ]);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(AdminCreatePasswordSheet), findsOneWidget);
      expect(find.text('ADMINISTRADOR CREADO'), findsOneWidget);
      expect(find.text('camila.rojas@gmail.com'), findsOneWidget);
      expect(find.text('K7mQ2xP4vRzs'), findsOneWidget);
      expect(find.textContaining('se muestra una sola vez'), findsOneWidget);
      expect(
        find.textContaining('En su primer inicio de sesión se le pedirá crear'),
        findsOneWidget,
      );
      expect(find.text('LISTO'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('el botón muestra "Creando…" y se bloquea mientras espera', (
    tester,
  ) async {
    _telefono(tester);
    final backend = _Backend()..pendiente = Completer<String>();
    await _abrir(tester, await _escuelas(), backend);

    await _llenar(tester);
    await tester.tap(_botonCrear);
    await tester.pump();

    expect(find.text('CREANDO…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Un segundo toque no dispara otra creación.
    await tester.tap(find.text('CREANDO…'));
    await tester.pump();
    expect(backend.llamadas, hasLength(1));

    backend.pendiente!.complete('Abcd2345Efgh');
    await tester.pumpAndSettle();
    expect(find.text('Abcd2345Efgh'), findsOneWidget);
  });

  group('hoja de contraseña', () {
    final copiados = <String>[];

    setUp(() {
      copiados.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copiados.add((call.arguments as Map)['text'] as String);
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Future<_Backend> abrirHoja(WidgetTester tester) async {
      _telefono(tester);
      final backend = _Backend();
      await _abrir(tester, await _escuelas(), backend);
      await _llenar(tester);
      await tester.tap(_botonCrear);
      await tester.pumpAndSettle();
      return backend;
    }

    testWidgets('copiar guarda la contraseña y avisa "Contraseña copiada"', (
      tester,
    ) async {
      await abrirHoja(tester);

      await tester.tap(find.byTooltip('Copiar'));
      await tester.pump();

      expect(copiados, ['K7mQ2xP4vRzs']);
      expect(find.text('Contraseña copiada'), findsOneWidget);
      // El icono confirma la copia dentro de la hoja.
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    });

    testWidgets('no se puede descartar tocando fuera ni con atrás', (
      tester,
    ) async {
      await abrirHoja(tester);

      await tester.tapAt(const Offset(187, 20));
      await tester.pumpAndSettle();
      expect(find.byType(AdminCreatePasswordSheet), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AdminCreatePasswordSheet), findsOneWidget);

      await tester.drag(
        find.byType(AdminCreatePasswordSheet),
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AdminCreatePasswordSheet), findsOneWidget);
    });

    testWidgets('"Listo" cierra la hoja y limpia el formulario', (
      tester,
    ) async {
      await abrirHoja(tester);

      await tester.tap(find.text('LISTO'));
      await tester.pumpAndSettle();

      expect(find.byType(AdminCreatePasswordSheet), findsNothing);
      for (var i = 0; i < 3; i++) {
        final campo = tester.widget<TextFormField>(
          find.byType(TextFormField).at(i),
        );
        expect(campo.controller!.text, isEmpty);
      }
      // El botón vuelve a su estado normal.
      expect(_botonCrear, findsOneWidget);
    });

    testWidgets('la hoja cabe en un teléfono bajo sin overflow', (
      tester,
    ) async {
      _telefono(tester, ancho: 320, alto: 560);
      final backend = _Backend()..password = 'WwWwWwWwWwWw';
      await _abrir(tester, await _escuelas(), backend);
      await _llenar(tester);
      await tester.tap(_botonCrear);
      await tester.pumpAndSettle();

      expect(find.byType(AdminCreatePasswordSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('errores del backend', () {
    Future<void> intentar(WidgetTester tester, _Backend backend) async {
      _telefono(tester);
      await _abrir(tester, await _escuelas(), backend);
      await _llenar(tester);
      await tester.tap(_botonCrear);
      await tester.pumpAndSettle();
    }

    testWidgets('already-exists', (tester) async {
      await intentar(
        tester,
        _Backend()..falla = _FnError('already-exists', ''),
      );
      expect(find.text('Ya existe una cuenta con ese correo'), findsOneWidget);
      expect(find.byType(AdminCreatePasswordSheet), findsNothing);
      // El formulario conserva lo escrito y el botón vuelve a estar activo.
      expect(find.text('Rojas'), findsOneWidget);
      expect(_botonCrear, findsOneWidget);
    });

    testWidgets('permission-denied', (tester) async {
      await intentar(
        tester,
        _Backend()..falla = _FnError('permission-denied', ''),
      );
      expect(
        find.text('Solo un administrador puede crear otros administradores'),
        findsOneWidget,
      );
    });

    testWidgets('invalid-argument muestra el mensaje del backend', (
      tester,
    ) async {
      await intentar(
        tester,
        _Backend()..falla = _FnError('invalid-argument', 'Correo no permitido'),
      );
      expect(find.text('Correo no permitido'), findsOneWidget);
    });

    testWidgets('error inesperado muestra el mensaje genérico', (tester) async {
      await intentar(tester, _Backend()..falla = StateError('boom'));
      expect(
        find.text('No se pudo crear el administrador. Intenta de nuevo.'),
        findsOneWidget,
      );
      expect(_botonCrear, findsOneWidget);
    });
  });

  testWidgets('layout sin overflow en 375 pt con el teclado abierto', (
    tester,
  ) async {
    _telefono(tester);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
          child: child!,
        ),
        home: AdminCreateAdminPage(
          firestore: await _escuelas(),
          crearAdmin: _Backend().call,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
