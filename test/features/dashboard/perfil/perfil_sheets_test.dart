import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/perfil_sheets.dart';

import 'perfil_test_fonts.dart';

void _telefono(WidgetTester tester) {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Resultado de la última hoja abierta (el `Navigator.pop` del contenido).
class _Resultado {
  Object? valor;
  bool cerrada = false;
}

/// Abre [contenido] con `showDashSheet` desde un botón y espera a que
/// termine la animación.
Future<_Resultado> _abrir(WidgetTester tester, Widget contenido) async {
  _telefono(tester);
  final resultado = _Resultado();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              resultado.valor = await showDashSheet<Object>(
                context,
                builder: (_) => contenido,
              );
              resultado.cerrada = true;
            },
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return resultado;
}

void main() {
  setUpAll(cargarFuentesReales);

  group('PerfilPasswordSheet', () {
    Future<void> escribir(
      WidgetTester tester, {
      required String nueva,
      required String confirmar,
    }) async {
      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), nueva);
      await tester.enterText(campos.at(1), confirmar);
    }

    testWidgets('muestra título, dos campos y el botón', (tester) async {
      await _abrir(tester, PerfilPasswordSheet(onSubmit: (_) async => null));

      expect(find.text('CAMBIAR CONTRASEÑA'), findsOneWidget);
      expect(find.text('NUEVA CONTRASEÑA'), findsOneWidget);
      expect(find.text('CONFIRMAR CONTRASEÑA'), findsOneWidget);
      expect(find.text('ACTUALIZAR CONTRASEÑA'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('contraseña corta: mismo texto de error y no envía', (
      tester,
    ) async {
      var envios = 0;
      await _abrir(
        tester,
        PerfilPasswordSheet(
          onSubmit: (_) async {
            envios++;
            return null;
          },
        ),
      );

      await escribir(tester, nueva: '12345', confirmar: '12345');
      await tester.tap(find.text('ACTUALIZAR CONTRASEÑA'));
      await tester.pump();

      expect(
        find.text('La contraseña debe tener al menos 6 caracteres'),
        findsOneWidget,
      );
      expect(envios, 0);
    });

    testWidgets('campos vacíos no envían', (tester) async {
      var envios = 0;
      await _abrir(
        tester,
        PerfilPasswordSheet(
          onSubmit: (_) async {
            envios++;
            return null;
          },
        ),
      );

      await tester.tap(find.text('ACTUALIZAR CONTRASEÑA'));
      await tester.pump();

      expect(
        find.text('La contraseña debe tener al menos 6 caracteres'),
        findsOneWidget,
      );
      expect(envios, 0);
    });

    testWidgets('confirmación distinta: mismo texto de error y no envía', (
      tester,
    ) async {
      var envios = 0;
      await _abrir(
        tester,
        PerfilPasswordSheet(
          onSubmit: (_) async {
            envios++;
            return null;
          },
        ),
      );

      await escribir(tester, nueva: 'secreto1', confirmar: 'secreto2');
      await tester.tap(find.text('ACTUALIZAR CONTRASEÑA'));
      await tester.pump();

      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
      expect(envios, 0);
    });

    testWidgets(
      'válida: llama a onSubmit con la contraseña y cierra con true',
      (tester) async {
        String? recibida;
        final resultado = await _abrir(
          tester,
          PerfilPasswordSheet(
            onSubmit: (nueva) async {
              recibida = nueva;
              return null;
            },
          ),
        );

        await escribir(tester, nueva: 'secreto1', confirmar: 'secreto1');
        await tester.tap(find.text('ACTUALIZAR CONTRASEÑA'));
        await tester.pumpAndSettle();

        expect(recibida, 'secreto1');
        expect(resultado.cerrada, isTrue);
        expect(resultado.valor, true);
        expect(find.text('CAMBIAR CONTRASEÑA'), findsNothing);
      },
    );

    testWidgets('si falla: la hoja sigue abierta con el mensaje y permite '
        'reintentar', (tester) async {
      var intento = 0;
      final resultado = await _abrir(
        tester,
        PerfilPasswordSheet(
          onSubmit: (_) async {
            intento++;
            return intento == 1
                ? 'Por seguridad, vuelve a iniciar sesión para cambiar tu contraseña.'
                : null;
          },
        ),
      );

      await escribir(tester, nueva: 'secreto1', confirmar: 'secreto1');
      await tester.tap(find.text('ACTUALIZAR CONTRASEÑA'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Por seguridad, vuelve a iniciar sesión para cambiar tu contraseña.',
        ),
        findsOneWidget,
      );
      expect(resultado.cerrada, isFalse);

      await tester.tap(find.text('ACTUALIZAR CONTRASEÑA'));
      await tester.pumpAndSettle();

      expect(intento, 2);
      expect(resultado.valor, true);
    });

    testWidgets('mientras envía muestra el spinner y no reenvía', (
      tester,
    ) async {
      var envios = 0;
      await _abrir(
        tester,
        PerfilPasswordSheet(
          onSubmit: (_) async {
            envios++;
            await Future<void>.delayed(const Duration(seconds: 1));
            return 'error';
          },
        ),
      );

      await escribir(tester, nueva: 'secreto1', confirmar: 'secreto1');
      await tester.tap(find.text('ACTUALIZAR CONTRASEÑA'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('ACTUALIZAR CONTRASEÑA'), findsNothing);

      await tester.pumpAndSettle();
      expect(envios, 1);
    });

    testWidgets('el ojo alterna la visibilidad de cada campo', (tester) async {
      await _abrir(tester, PerfilPasswordSheet(onSubmit: (_) async => null));

      EditableText campo(int i) => tester.widget<EditableText>(
        find.descendant(
          of: find.byType(TextFormField).at(i),
          matching: find.byType(EditableText),
        ),
      );

      expect(campo(0).obscureText, isTrue);
      expect(campo(1).obscureText, isTrue);

      await tester.tap(find.byTooltip('Mostrar contraseña').first);
      await tester.pump();

      expect(campo(0).obscureText, isFalse);
      expect(campo(1).obscureText, isTrue);
    });
  });

  group('PerfilAddressSheet', () {
    testWidgets('parte con la dirección actual y "Listo" devuelve el texto '
        'recortado', (tester) async {
      final resultado = await _abrir(
        tester,
        const PerfilAddressSheet(initial: 'Calle Vieja 1'),
      );

      expect(find.text('Calle Vieja 1'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField),
        '  Av. Nueva 456, Santiago  ',
      );
      await tester.tap(find.text('LISTO'));
      await tester.pumpAndSettle();

      expect(resultado.valor, 'Av. Nueva 456, Santiago');
    });

    testWidgets('se puede vaciar la dirección', (tester) async {
      final resultado = await _abrir(
        tester,
        const PerfilAddressSheet(initial: 'Calle Vieja 1'),
      );

      await tester.enterText(find.byType(TextFormField), '');
      await tester.tap(find.text('LISTO'));
      await tester.pumpAndSettle();

      expect(resultado.valor, '');
    });

    testWidgets('descartar la hoja no devuelve nada', (tester) async {
      final resultado = await _abrir(
        tester,
        const PerfilAddressSheet(initial: 'Calle Vieja 1'),
      );

      await tester.tapAt(const Offset(187, 20));
      await tester.pumpAndSettle();

      expect(resultado.cerrada, isTrue);
      expect(resultado.valor, isNull);
    });
  });

  group('PerfilPhotoSourceSheet', () {
    testWidgets('Cámara devuelve ImageSource.camera', (tester) async {
      final resultado = await _abrir(tester, const PerfilPhotoSourceSheet());

      expect(find.text('SELECCIONAR FOTO'), findsOneWidget);
      await tester.tap(find.text('Cámara'));
      await tester.pumpAndSettle();

      expect(resultado.valor, ImageSource.camera);
    });

    testWidgets('Galería devuelve ImageSource.gallery', (tester) async {
      final resultado = await _abrir(tester, const PerfilPhotoSourceSheet());

      await tester.tap(find.text('Galería'));
      await tester.pumpAndSettle();

      expect(resultado.valor, ImageSource.gallery);
    });
  });

  group('PerfilDeleteSheet', () {
    testWidgets('mantiene el texto de la confirmación y no desborda', (
      tester,
    ) async {
      await _abrir(tester, const PerfilDeleteSheet());

      expect(find.text('¿ELIMINAR TU CUENTA?'), findsOneWidget);
      expect(
        find.textContaining('Esta acción es permanente: se borrarán tu perfil'),
        findsOneWidget,
      );
      expect(find.textContaining('válido por 24 horas'), findsOneWidget);
      expect(find.text('ENVIAR CORREO DE CONFIRMACIÓN'), findsOneWidget);
      expect(find.text('CANCELAR'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('confirmar devuelve true', (tester) async {
      final resultado = await _abrir(tester, const PerfilDeleteSheet());

      await tester.tap(find.text('ENVIAR CORREO DE CONFIRMACIÓN'));
      await tester.pumpAndSettle();

      expect(resultado.valor, true);
    });

    testWidgets('cancelar devuelve false', (tester) async {
      final resultado = await _abrir(tester, const PerfilDeleteSheet());

      await tester.tap(find.text('CANCELAR'));
      await tester.pumpAndSettle();

      expect(resultado.valor, false);
    });
  });
}
