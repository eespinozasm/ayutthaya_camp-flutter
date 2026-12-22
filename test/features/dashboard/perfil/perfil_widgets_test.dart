import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/perfil_snack.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/perfil_widgets.dart';

import 'perfil_test_fonts.dart';

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: DashColors.bg,
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: child,
    ),
  ),
);

/// Teléfono angosto (375 pt) con las fuentes reales cargadas.
void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(cargarFuentesReales);

  group('PerfilHeader', () {
    testWidgets('título en mayúsculas y botón atrás', (tester) async {
      _telefono(tester);
      var atras = 0;
      await tester.pumpWidget(
        _app(PerfilHeader(title: 'Mi perfil', onBack: () => atras++)),
      );

      expect(find.text('MI PERFIL'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      expect(atras, 1);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('refrescando muestra el spinner', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(PerfilHeader(title: 'Mi perfil', onBack: () {}, refreshing: true)),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('PerfilAvatar', () {
    testWidgets('sin foto muestra la inicial', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(_app(const PerfilAvatar(inicial: 'E')));

      expect(find.text('E'), findsOneWidget);
      expect(find.byIcon(Icons.photo_camera_rounded), findsOneWidget);
    });

    testWidgets('sin nombre ni foto muestra un icono de persona', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(_app(const PerfilAvatar(inicial: '')));

      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    });

    testWidgets('con foto usa Image.network', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          const PerfilAvatar(
            inicial: 'E',
            photoUrl: 'https://example.com/foto.jpg',
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('la insignia de cámara dispara el cambio de foto', (
      tester,
    ) async {
      _telefono(tester);
      var toques = 0;
      await tester.pumpWidget(
        _app(PerfilAvatar(inicial: 'E', onChangePhoto: () => toques++)),
      );

      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      expect(toques, 1);
    });

    testWidgets('subiendo: spinner y la insignia no responde', (tester) async {
      _telefono(tester);
      var toques = 0;
      await tester.pumpWidget(
        _app(
          PerfilAvatar(
            inicial: 'E',
            uploading: true,
            onChangePhoto: () => toques++,
          ),
        ),
      );

      expect(find.byIcon(Icons.photo_camera_rounded), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(CircularProgressIndicator));
      expect(toques, 0);
    });
  });

  group('PerfilIdentityCard', () {
    testWidgets('nombre en mayúsculas, correo y chip de rango', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          const PerfilIdentityCard(
            name: 'Exequiel Espinoza',
            email: 'exequiel@correo.cl',
            rankLabel: 'Nak Rian IV',
            rankColor: Color(0xFF6DA8FF),
          ),
        ),
      );

      expect(find.text('EXEQUIEL ESPINOZA'), findsOneWidget);
      expect(find.text('exequiel@correo.cl'), findsOneWidget);
      expect(find.text('NAK RIAN IV'), findsOneWidget);
      expect(find.text('E'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'el chip de rango se ajusta al texto (no ocupa todo el ancho)',
      (tester) async {
        _telefono(tester);
        await tester.pumpWidget(
          _app(
            const PerfilIdentityCard(
              name: 'Exequiel Espinoza',
              email: 'exequiel@correo.cl',
              rankLabel: 'Nak Rian IV',
              rankColor: Color(0xFF6DA8FF),
            ),
          ),
        );

        final chip = tester.getSize(find.byType(PerfilRankChip));
        final texto = tester.getSize(find.text('NAK RIAN IV'));
        expect(chip.height, 24);
        expect(chip.width, closeTo(texto.width + 20, 0.5));
      },
    );

    testWidgets('sin rango cargado no muestra el chip', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          const PerfilIdentityCard(name: 'Ana Rojas', email: 'ana@correo.cl'),
        ),
      );

      expect(find.byType(PerfilRankChip), findsNothing);
    });

    testWidgets('nombre y correo largos no desbordan en 375 pt', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          const PerfilIdentityCard(
            name: 'Maximiliano Alejandro Fernández de la Vega Rodríguez',
            email: 'maximiliano.fernandez.de.la.vega.rodriguez@correolargo.com',
            rankLabel: 'Yod Muay I',
            rankColor: Color(0xFFD4AF37),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('PerfilDataCard', () {
    Widget tarjeta({
      DateTime? nacimiento,
      String direccion = '',
      String? emailError,
      VoidCallback? onBirth,
      VoidCallback? onAddress,
      String name = 'Exequiel Espinoza',
      String email = 'exequiel@correo.cl',
    }) => _app(
      PerfilDataCard(
        name: name,
        email: email,
        birthDate: nacimiento,
        address: direccion,
        emailError: emailError,
        onEditBirth: onBirth ?? () {},
        onEditAddress: onAddress ?? () {},
      ),
    );

    testWidgets('nombre y correo llevan candado; nacimiento y dirección no', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        tarjeta(
          nacimiento: DateTime(1992, 3, 14),
          direccion: 'Av. Providencia 1234, Santiago',
        ),
      );

      expect(find.text('NOMBRE'), findsOneWidget);
      expect(find.text('Exequiel Espinoza'), findsOneWidget);
      expect(find.text('CORREO'), findsOneWidget);
      expect(find.text('exequiel@correo.cl'), findsOneWidget);
      expect(find.text('NACIMIENTO'), findsOneWidget);
      expect(find.text('14/03/1992'), findsOneWidget);
      expect(find.text('DIRECCIÓN'), findsOneWidget);
      expect(find.text('Av. Providencia 1234, Santiago'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin fecha ni dirección muestra textos de ayuda', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(tarjeta());

      expect(find.text('Seleccionar fecha de nacimiento'), findsOneWidget);
      expect(find.text('Agregar dirección'), findsOneWidget);
    });

    testWidgets('las filas editables abren su editor', (tester) async {
      _telefono(tester);
      var nacimiento = 0;
      var direccion = 0;
      await tester.pumpWidget(
        tarjeta(onBirth: () => nacimiento++, onAddress: () => direccion++),
      );

      await tester.tap(find.text('Seleccionar fecha de nacimiento'));
      await tester.tap(find.text('Agregar dirección'));

      expect(nacimiento, 1);
      expect(direccion, 1);
    });

    testWidgets('las filas de solo lectura no reaccionan al toque', (
      tester,
    ) async {
      _telefono(tester);
      var toques = 0;
      await tester.pumpWidget(
        tarjeta(onBirth: () => toques++, onAddress: () => toques++),
      );

      await tester.tap(find.text('Exequiel Espinoza'));
      await tester.tap(find.text('exequiel@correo.cl'));

      expect(toques, 0);
    });

    testWidgets('muestra el error del correo bajo la fila', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        tarjeta(email: '', emailError: 'El correo es requerido'),
      );

      expect(find.text('El correo es requerido'), findsOneWidget);
    });

    testWidgets('valores largos no desbordan en 375 pt', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        tarjeta(
          name: 'Maximiliano Alejandro Fernández de la Vega Rodríguez Soto',
          email: 'maximiliano.fernandez.de.la.vega.rodriguez@correolargo.com',
          nacimiento: DateTime(1992, 3, 14),
          direccion:
              'Avenida Libertador Bernardo O\'Higgins 12345, departamento 1802, '
              'torre B, comuna de Estación Central, Región Metropolitana',
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('PerfilActionRow', () {
    testWidgets('muestra título y subtítulo y responde al toque', (
      tester,
    ) async {
      _telefono(tester);
      var toques = 0;
      await tester.pumpWidget(
        _app(
          PerfilActionRow(
            icon: Icons.lock_outline_rounded,
            title: 'Cambiar contraseña',
            subtitle: 'Elige una nueva contraseña',
            onTap: () => toques++,
          ),
        ),
      );

      expect(find.text('Elige una nueva contraseña'), findsOneWidget);
      await tester.tap(find.text('Cambiar contraseña'));
      expect(toques, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('PerfilFooterActions', () {
    Widget pie({
      bool saliendo = false,
      bool eliminando = false,
      VoidCallback? onLogout,
      VoidCallback? onDelete,
    }) => _app(
      PerfilFooterActions(
        loggingOut: saliendo,
        requestingDeletion: eliminando,
        onLogout: onLogout ?? () {},
        onDeleteAccount: onDelete ?? () {},
      ),
    );

    testWidgets('cerrar sesión y eliminar cuenta disparan sus acciones', (
      tester,
    ) async {
      _telefono(tester);
      var salir = 0;
      var eliminar = 0;
      await tester.pumpWidget(
        pie(onLogout: () => salir++, onDelete: () => eliminar++),
      );

      await tester.tap(find.text('Cerrar sesión'));
      await tester.tap(find.text('Eliminar cuenta'));

      expect(salir, 1);
      expect(eliminar, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cerrando sesión: texto de progreso y sin acción', (
      tester,
    ) async {
      _telefono(tester);
      var salir = 0;
      await tester.pumpWidget(pie(saliendo: true, onLogout: () => salir++));

      expect(find.text('Cerrando sesión...'), findsOneWidget);
      await tester.tap(find.text('Cerrando sesión...'));
      expect(salir, 0);
    });

    testWidgets('enviando correo de eliminación: texto y sin acción', (
      tester,
    ) async {
      _telefono(tester);
      var eliminar = 0;
      await tester.pumpWidget(
        pie(eliminando: true, onDelete: () => eliminar++),
      );

      expect(find.text('Enviando correo...'), findsOneWidget);
      await tester.tap(find.text('Enviando correo...'));
      expect(eliminar, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('mostrarPerfilSnack', () {
    Future<void> mostrar(
      WidgetTester tester,
      String texto,
      PerfilSnackKind kind,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => mostrarPerfilSnack(context, texto, kind: kind),
                child: const Text('mostrar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('mostrar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('ok: texto intacto, flotante y borde verde', (tester) async {
      _telefono(tester);
      await mostrar(
        tester,
        'Perfil actualizado exitosamente',
        PerfilSnackKind.ok,
      );

      expect(find.text('Perfil actualizado exitosamente'), findsOneWidget);
      final snack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snack.behavior, SnackBarBehavior.floating);
      expect(snack.backgroundColor, DashColors.surface);
      final borde = (snack.shape! as RoundedRectangleBorder).side.color;
      expect(borde.g, greaterThan(borde.r));
    });

    testWidgets('error: borde rojo', (tester) async {
      _telefono(tester);
      await mostrar(tester, 'Algo falló', PerfilSnackKind.error);

      final snack = tester.widget<SnackBar>(find.byType(SnackBar));
      final borde = (snack.shape! as RoundedRectangleBorder).side.color;
      expect(borde.r, greaterThan(borde.g));
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    });

    testWidgets('un mensaje largo no desborda en 375 pt', (tester) async {
      _telefono(tester);
      await mostrar(
        tester,
        'Te enviamos un correo para confirmar la eliminación. '
        'Revisa tu bandeja de entrada (y spam). El enlace dura 24 horas.',
        PerfilSnackKind.info,
      );

      expect(tester.takeException(), isNull);
    });
  });
}
