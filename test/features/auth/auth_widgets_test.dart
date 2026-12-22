import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_form_utils.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_password_requirements.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_school_selector.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_sheets.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_widgets.dart';

import 'auth_test_fonts.dart';

void _telefono(
  WidgetTester tester, {
  double ancho = 375,
  double alto = 812,
  double barraEstado = 44,
  double barraInferior = 34,
}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(
    top: barraEstado,
    bottom: barraInferior,
  );
  tester.view.viewPadding = FakeViewPadding(
    top: barraEstado,
    bottom: barraInferior,
  );
  addTearDown(tester.view.reset);
}

Widget _app(Widget home) => MaterialApp(
  theme: ThemeData(brightness: Brightness.dark),
  home: home,
);

Future<void> _noExcede(WidgetTester tester, Finder texto) async {
  final p = tester.renderObject<RenderParagraph>(texto);
  expect(p.didExceedMaxLines, isFalse, reason: 'texto recortado');
}

void main() {
  setUpAll(cargarFuentesReales);

  group('AuthScaffold', () {
    testWidgets('fondo y vista de scroll cubren toda la pantalla, también '
        'bajo la barra de estado', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          const AuthScaffold(
            child: SizedBox(key: Key('contenido'), height: 100),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const pantalla = Rect.fromLTWH(0, 0, 375, 812);
      expect(tester.getRect(find.byType(AuthBackground)), pantalla);

      // La vista scrolleable ocupa toda la pantalla (no solo la zona segura):
      // el brillo del logo no se recorta contra el borde de la barra de
      // estado, y además no recorta a sus hijos.
      expect(tester.getRect(find.byType(SingleChildScrollView)), pantalla);
      final scroll = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView),
      );
      expect(scroll.clipBehavior, Clip.none);

      // El contenido sí respeta la barra de estado.
      expect(
        tester.getTopLeft(find.byKey(const Key('contenido'))).dy,
        greaterThanOrEqualTo(44),
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, DashColors.bg);
      expect(scaffold.resizeToAvoidBottomInset, isTrue);
    });

    testWidgets('el brillo naranja llega hasta el borde superior de la '
        'pantalla y el fondo inferior es casi negro', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(const AuthScaffold(child: SizedBox(height: 10))),
      );
      await tester.pumpAndSettle();

      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find
            .descendant(
              of: find.byType(AuthBackground),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage();
        return image.toByteData(format: ui.ImageByteFormat.rawRgba);
      });
      expect(bytes, isNotNull);

      int canal(int x, int y, int c) => bytes!.getUint8((y * 375 + x) * 4 + c);

      // Pixel en pleno hueco de la barra de estado, centrado.
      final rojoArriba = canal(187, 12, 0);
      final azulArriba = canal(187, 12, 2);
      expect(
        rojoArriba - azulArriba,
        greaterThan(25),
        reason: 'el brillo debe verse tras la barra de estado',
      );

      // Abajo el fondo es el negro de la app, sin tinte naranja.
      final rojoAbajo = canal(187, 800, 0);
      final azulAbajo = canal(187, 800, 2);
      expect(rojoAbajo - azulAbajo, lessThan(8));
      expect(rojoAbajo, lessThan(0x20));
    });

    testWidgets('limita el ancho a ~450 y el contenido scrollea', (
      tester,
    ) async {
      _telefono(tester, ancho: 800, alto: 500);
      await tester.pumpWidget(
        _app(
          const AuthScaffold(
            child: SizedBox(key: Key('contenido'), height: 1200),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byKey(const Key('contenido'))).width, 450);

      final controller = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      expect(controller.maxScrollExtent, greaterThan(0));
    });

    testWidgets('con el teclado abierto no desborda', (tester) async {
      _telefono(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpWidget(
        _app(
          const AuthScaffold(
            child: Column(
              children: [
                SizedBox(height: 500, child: Placeholder()),
                SizedBox(height: 100),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('muestra el botón de volver (leading) sobre el contenido', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          const AuthScaffold(
            leading: SizedBox(key: Key('leading'), width: 44, height: 44),
            child: SizedBox(key: Key('contenido'), height: 100),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.byKey(const Key('leading'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('contenido'))).dy),
      );
      expect(tester.getTopLeft(find.byKey(const Key('leading'))).dx, 18);
    });
  });

  group('requisitos de contraseña', () {
    testWidgets('el chip cumplido se pinta verde con check y el pendiente '
        'en gris', (tester) async {
      await tester.pumpWidget(
        _app(
          const Scaffold(
            body: Column(
              children: [
                AuthRequirementChip(label: 'Cumplido', met: true),
                AuthRequirementChip(label: 'Pendiente', met: false),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Color colorDe(String texto) =>
          DefaultTextStyle.of(tester.element(find.text(texto))).style.color!;

      expect(colorDe('Cumplido'), authRequirementMetColor);
      expect(colorDe('Pendiente'), DashColors.muted);
      // Solo el cumplido lleva check.
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('los chips reaccionan en vivo a lo que se escribe', (
      tester,
    ) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await tester.pumpWidget(
        _app(Scaffold(body: AuthPasswordRequirements(controller: ctrl))),
      );

      int verdes() => find.byIcon(Icons.check_rounded).evaluate().length;
      expect(find.text('10+ caracteres'), findsOneWidget);
      expect(find.text('Mayúscula'), findsOneWidget);
      expect(find.text('Letras y números'), findsOneWidget);
      expect(verdes(), 0);

      ctrl.text = 'Abc';
      await tester.pumpAndSettle();
      expect(verdes(), 1); // Mayúscula

      ctrl.text = 'Abcdefghi1';
      await tester.pumpAndSettle();
      expect(verdes(), 3);

      ctrl.text = 'abcdefghi1';
      await tester.pumpAndSettle();
      expect(verdes(), 2); // sin mayúscula
    });
  });

  group('AuthSchoolSelector', () {
    Widget selector({
      bool loading = false,
      String? error,
      List<School> schools = const [],
      School? selected,
      bool busy = false,
      ValueChanged<School?>? onChanged,
      VoidCallback? onRetry,
      VoidCallback? onCreateDemo,
    }) => _app(
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            child: AuthSchoolSelector(
              loading: loading,
              error: error,
              schools: schools,
              selected: selected,
              busy: busy,
              onChanged: onChanged ?? (_) {},
              onRetry: onRetry ?? () {},
              onCreateDemo: onCreateDemo ?? () {},
            ),
          ),
        ),
      ),
    );

    testWidgets('cargando', (tester) async {
      await tester.pumpWidget(selector(loading: true));
      expect(find.text('Cargando escuelas...'), findsOneWidget);
      expect(find.text('ESCUELA'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('error con reintentar', (tester) async {
      var reintentos = 0;
      await tester.pumpWidget(
        selector(
          error: 'No se pudieron cargar las escuelas: boom',
          onRetry: () => reintentos++,
        ),
      );
      expect(
        find.text('No se pudieron cargar las escuelas: boom'),
        findsOneWidget,
      );
      await tester.tap(find.text('REINTENTAR'));
      expect(reintentos, 1);
    });

    testWidgets('sin escuelas ofrece crear de ejemplo', (tester) async {
      var creadas = 0;
      await tester.pumpWidget(selector(onCreateDemo: () => creadas++));
      expect(find.text('No hay escuelas disponibles'), findsOneWidget);
      expect(
        find.text('Necesitas crear escuelas en Firestore primero.'),
        findsOneWidget,
      );
      await tester.tap(find.text('CREAR ESCUELAS DE EJEMPLO'));
      expect(creadas, 1);
    });

    testWidgets('lista: muestra la elegida y permite cambiar', (tester) async {
      const a = School(id: 'a', name: 'Ayutthaya Santiago');
      const b = School(id: 'b', name: '');
      School? elegida = a;
      await tester.pumpWidget(
        selector(
          schools: const [a, b],
          selected: a,
          onChanged: (v) => elegida = v,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ESCUELA'), findsOneWidget); // etiqueta siempre visible
      expect(find.text('Ayutthaya Santiago'), findsOneWidget);

      await tester.tap(find.text('Ayutthaya Santiago'));
      await tester.pumpAndSettle();
      // Una escuela sin nombre se lista por su id.
      await tester.tap(find.text('b').last);
      await tester.pumpAndSettle();
      expect(elegida, b);
    });

    testWidgets('ocupado: el dropdown queda deshabilitado', (tester) async {
      const a = School(id: 'a', name: 'Una');
      var cambios = 0;
      await tester.pumpWidget(
        selector(
          schools: const [a],
          selected: a,
          busy: true,
          onChanged: (_) => cambios++,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Una'), warnIfMissed: false);
      await tester.pumpAndSettle();
      // No se abrió el menú: solo hay un texto 'Una'.
      expect(find.text('Una'), findsOneWidget);
      expect(cambios, 0);
    });

    test('School.displayName cae al id cuando no hay nombre', () {
      expect(const School(id: 'x1', name: '').displayName, 'x1');
      expect(const School(id: 'x1', name: 'Camp').displayName, 'Camp');
    });
  });

  group('hojas inferiores', () {
    Future<void> abrirHoja(
      WidgetTester tester,
      Future<void> Function(BuildContext) abrir,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => abrir(context),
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

    testWidgets('correo no verificado: texto, reenviar y cerrar', (
      tester,
    ) async {
      var reenvios = 0;
      await abrirHoja(
        tester,
        (c) => showEmailNotVerifiedSheet(
          c,
          email: 'ana@test.cl',
          onResend: () async => reenvios++,
        ),
      );

      expect(find.text('VERIFICA TU CORREO'), findsOneWidget);
      expect(
        find.textContaining('Tu cuenta "ana@test.cl" aún no está verificada.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Puedes reenviar el correo de verificación'),
        findsOneWidget,
      );
      // Es una hoja inferior, no un diálogo.
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);

      await tester.tap(find.text('REENVIAR VERIFICACIÓN'));
      await tester.pumpAndSettle();
      expect(reenvios, 1);
      // Tras reenviar la hoja se cierra.
      expect(find.byType(EmailNotVerifiedSheet), findsNothing);
    });

    testWidgets('correo no verificado: Cerrar descarta sin reenviar', (
      tester,
    ) async {
      var reenvios = 0;
      await abrirHoja(
        tester,
        (c) => showEmailNotVerifiedSheet(
          c,
          email: 'ana@test.cl',
          onResend: () async => reenvios++,
        ),
      );
      await tester.tap(find.text('CERRAR'));
      await tester.pumpAndSettle();
      expect(find.byType(EmailNotVerifiedSheet), findsNothing);
      expect(reenvios, 0);
    });

    testWidgets('mientras reenvía, "Cerrar" está deshabilitado', (
      tester,
    ) async {
      final pendiente = _Pendiente();
      await abrirHoja(
        tester,
        (c) => showEmailNotVerifiedSheet(
          c,
          email: 'ana@test.cl',
          onResend: () => pendiente.future,
        ),
      );
      await tester.tap(find.text('REENVIAR VERIFICACIÓN'));
      await tester.pump(const Duration(milliseconds: 50));

      // Cargando: el botón muestra el spinner en vez del texto.
      expect(find.text('REENVIAR VERIFICACIÓN'), findsNothing);
      await tester.tap(find.text('CERRAR'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(EmailNotVerifiedSheet), findsOneWidget);

      pendiente.completar();
      await tester.pumpAndSettle();
      expect(find.byType(EmailNotVerifiedSheet), findsNothing);
    });

    testWidgets('beta: dos pasos con sus links y copiar', (tester) async {
      String? copiado;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiado = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await abrirHoja(
        tester,
        (c) => showBetaInviteSheet(
          c,
          groupUrl: 'https://grupo.test/x',
          inviteUrl: 'https://beta.test/y',
        ),
      );

      expect(find.text('¡YA ESTÁS INSCRITO!'), findsOneWidget);
      expect(
        find.text('Sigue estos 2 pasos desde tu teléfono Android:'),
        findsOneWidget,
      );
      expect(find.text('1. Únete al grupo de testers'), findsOneWidget);
      expect(
        find.text('2. Acepta la beta e instala desde Play Store'),
        findsOneWidget,
      );
      expect(find.text('https://grupo.test/x'), findsOneWidget);
      expect(find.text('https://beta.test/y'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      await tester.tap(find.byTooltip('Copiar link').last);
      await tester.pump();
      expect(copiado, 'https://beta.test/y');
      expect(find.byTooltip('Copiado'), findsOneWidget);

      await tester.tap(find.text('CERRAR'));
      await tester.pumpAndSettle();
      expect(find.byType(BetaInviteSheet), findsNothing);
    });

    testWidgets('beta: un solo link cuando no hay grupo', (tester) async {
      await abrirHoja(
        tester,
        (c) => showBetaInviteSheet(
          c,
          groupUrl: '',
          inviteUrl: 'https://beta.test/y',
        ),
      );
      expect(find.text('Link de la beta'), findsOneWidget);
      expect(find.textContaining('Copia este link y ábrelo'), findsOneWidget);
      expect(find.text('1. Únete al grupo de testers'), findsNothing);
    });
  });

  group('componentes sueltos', () {
    testWidgets('AuthLink deshabilitado no responde', (tester) async {
      var toques = 0;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Column(
              children: [
                AuthLink('Activo', onTap: () => toques++),
                const AuthLink('Inactivo', onTap: null),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Activo'));
      await tester.tap(find.text('Inactivo'));
      expect(toques, 1);
    });

    testWidgets('AuthOutlineButton dispara onPressed y respeta ancho', (
      tester,
    ) async {
      _telefono(tester);
      var toques = 0;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: AuthOutlineButton(
                label: 'Crear cuenta nueva',
                onPressed: () => toques++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('CREAR CUENTA NUEVA'));
      expect(toques, 1);
      await _noExcede(tester, find.text('CREAR CUENTA NUEVA'));
    });

    testWidgets('AuthVisibilityToggle cambia tooltip según el estado', (
      tester,
    ) async {
      var oculta = true;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => AuthVisibilityToggle(
                obscured: oculta,
                onPressed: () => setState(() => oculta = !oculta),
              ),
            ),
          ),
        ),
      );
      expect(find.byTooltip('Mostrar contraseña'), findsOneWidget);
      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(find.byTooltip('Ocultar contraseña'), findsOneWidget);
    });

    testWidgets('AuthFadeIn reinicia el fundido al cambiar de key', (
      tester,
    ) async {
      Widget vista(String k) => _app(
        Scaffold(
          body: AuthFadeIn(key: ValueKey(k), child: Text('vista $k')),
        ),
      );
      double opacidad() =>
          tester.widget<Opacity>(find.byType(Opacity).first).opacity;

      await tester.pumpWidget(vista('a'));
      await tester.pump(const Duration(seconds: 1));
      expect(opacidad(), 1);

      await tester.pumpWidget(vista('b'));
      await tester.pump(const Duration(milliseconds: 10));
      expect(opacidad(), lessThan(0.5));
      await tester.pump(const Duration(seconds: 1));
      expect(opacidad(), 1);
    });

    testWidgets('AuthBrandHeader muestra marca y cabe en 320 pt', (
      tester,
    ) async {
      _telefono(tester, ancho: 320, alto: 600);
      await tester.pumpWidget(
        _app(const AuthScaffold(child: AuthBrandHeader())),
      );
      await tester.pumpAndSettle();
      expect(find.text('AYUTTHAYA CAMP'), findsOneWidget);
      expect(find.text('MUAY THAI & FITNESS'), findsOneWidget);
      expect(find.byType(AuthLogo), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('showAuthSnack usa el color y el texto indicados', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showAuthSnack(
                  context,
                  'Hecho',
                  kind: AuthSnackKind.success,
                ),
                child: const Text('ok'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ok'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Hecho'), findsOneWidget);
      final snack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snack.backgroundColor, DashColors.green);
    });
  });

  group('findFormFieldState', () {
    testWidgets('llega al FormField interno de un DashTextField envuelto', (
      tester,
    ) async {
      final key = GlobalKey();
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Form(
              key: formKey,
              child: KeyedSubtree(
                key: key,
                child: DashTextField(
                  label: 'Nombre',
                  validator: (v) => (v ?? '').isEmpty ? 'Requerido' : null,
                ),
              ),
            ),
          ),
        ),
      );

      final estado = findFormFieldState(key.currentContext);
      expect(estado, isNotNull);
      expect(estado!.hasError, isFalse);

      formKey.currentState!.validate();
      await tester.pump();
      expect(findFormFieldState(key.currentContext)!.hasError, isTrue);
      expect(find.text('Requerido'), findsOneWidget);
    });

    test('devuelve null sin contexto', () {
      expect(findFormFieldState(null), isNull);
    });
  });
}

/// Futuro que se completa a mano.
class _Pendiente {
  final _c = Completer<void>();

  Future<void> get future => _c.future;

  void completar() => _c.complete();
}
