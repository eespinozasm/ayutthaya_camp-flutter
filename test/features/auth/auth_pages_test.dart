import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/auth/presentation/pages/beta_signup_page.dart';
import 'package:ayutthaya_camp/features/auth/presentation/pages/completar_sexo_page.dart';
import 'package:ayutthaya_camp/features/auth/presentation/pages/email_verification_page.dart';
import 'package:ayutthaya_camp/features/auth/presentation/pages/force_password_change_page.dart';
import 'package:ayutthaya_camp/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:ayutthaya_camp/features/auth/presentation/pages/login_page.dart';
import 'package:ayutthaya_camp/features/auth/presentation/pages/register_page.dart';
import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_sheets.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/auth_widgets.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

import 'auth_test_fonts.dart';

// ---------------------------------------------------------------------------
// Dobles de prueba
// ---------------------------------------------------------------------------

class _FakeUser extends Fake implements User {
  final bool verificado;
  final String correo = 'ana@test.cl';
  int recargas = 0;

  _FakeUser({this.verificado = false});

  @override
  bool get emailVerified => verificado;

  @override
  String? get email => correo;

  @override
  Future<void> reload() async => recargas++;
}

class _FakeAuth extends Fake implements FirebaseAuth {
  final User? usuario;
  int cierres = 0;

  _FakeAuth(this.usuario);

  @override
  User? get currentUser => usuario;

  @override
  Future<void> signOut() async => cierres++;
}

class _FakeAuthVM extends Fake implements AuthViewModel {
  bool loginOk = true;
  String? mensajeError;
  User? usuario;
  bool admin = false;
  Completer<void>? compuerta;
  int cierres = 0;
  final List<String> intentos = [];
  final List<String> cambios = [];
  Object? errorAlCambiar;

  @override
  Future<bool> login({required String email, required String password}) async {
    intentos.add('$email|$password');
    await compuerta?.future;
    return loginOk;
  }

  @override
  String? get error => mensajeError;

  @override
  User? get currentUser => usuario;

  @override
  bool get isAdmin => admin;

  @override
  bool get mustChangePassword => false;

  @override
  Future<void> logout() async => cierres++;

  @override
  Future<void> changeTemporaryPassword(String newPassword) async {
    cambios.add(newPassword);
    if (errorAlCambiar != null) throw errorAlCambiar!;
  }

  bool pideSexo = false;
  final List<SexoAlumno> sexosGuardados = [];

  @override
  bool get needsSexo => pideSexo;

  // No apaga pideSexo a propósito: así la navegación posterior vuelve a
  // CompletarSexoPage en vez de montar la app real (que necesita Firebase).
  @override
  Future<void> guardarSexo(SexoAlumno sexo) async {
    sexosGuardados.add(sexo);
  }
}

/// Firestore que falla mientras [falla] sea true y luego delega en uno real
/// en memoria.
class _FirestoreIntermitente extends Fake implements FirebaseFirestore {
  final FirebaseFirestore interno;
  bool falla = true;

  _FirestoreIntermitente(this.interno);

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    if (falla) throw Exception('sin red');
    return interno.collection(path);
  }
}

// ---------------------------------------------------------------------------
// Utilidades
// ---------------------------------------------------------------------------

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

Widget _app(
  Widget home, {
  _FakeAuthVM? vm,
  Map<String, WidgetBuilder> rutas = const {},
}) => Provider<AuthViewModel>.value(
  value: vm ?? _FakeAuthVM(),
  child: MaterialApp(
    theme: ThemeData(brightness: Brightness.dark),
    home: home,
    routes: rutas,
  ),
);

Widget _pantalla(String nombre) => Scaffold(body: Center(child: Text(nombre)));

/// TextFormField interno del DashTextField con esa etiqueta.
Finder _campo(String etiqueta) => find.descendant(
  of: find.byWidgetPredicate((w) => w is DashTextField && w.label == etiqueta),
  matching: find.byType(TextFormField),
);

Future<void> _escribir(
  WidgetTester tester,
  String etiqueta,
  String texto,
) async {
  await tester.ensureVisible(_campo(etiqueta));
  await tester.pump();
  await tester.enterText(_campo(etiqueta), texto);
  await tester.pump();
}

Future<void> _tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
}

void _sinTextoRecortado(WidgetTester tester, String texto) {
  final p = tester.renderObject<RenderParagraph>(find.text(texto));
  expect(p.didExceedMaxLines, isFalse, reason: '"$texto" aparece recortado');
}

bool _obscuro(WidgetTester tester, String etiqueta) => tester
    .widget<EditableText>(
      find.descendant(
        of: _campo(etiqueta),
        matching: find.byType(EditableText),
      ),
    )
    .obscureText;

Future<FakeFirebaseFirestore> _conEscuelas() async {
  final db = FakeFirebaseFirestore();
  await db.collection('schools').doc('s1').set({
    'name': 'Ayutthaya Camp Centro',
  });
  await db.collection('schools').doc('s2').set({
    'nombre': 'Ayutthaya Camp Norte',
  });
  return db;
}

void main() {
  setUpAll(() async {
    // Los view models falsos no son ChangeNotifier reales: se inyectan con
    // Provider.value y se desactiva el chequeo de tipos "Listenable".
    Provider.debugCheckInvalidValueType = null;
    await cargarFuentesReales();
  });

  // =========================================================================
  group('LoginPage', () {
    Future<_FakeAuthVM> abrir(
      WidgetTester tester, {
      double ancho = 375,
      double alto = 812,
      _FakeAuthVM? vm,
    }) async {
      _telefono(tester, ancho: ancho, alto: alto);
      final v = vm ?? _FakeAuthVM();
      await tester.pumpWidget(
        _app(
          const LoginPage(),
          vm: v,
          rutas: {
            '/forgot-password': (_) => _pantalla('PANTALLA_RECUPERAR'),
            '/register': (_) => _pantalla('PANTALLA_REGISTRO'),
          },
        ),
      );
      await tester.pumpAndSettle();
      return v;
    }

    testWidgets('muestra marca, formulario y pie, bajo la barra de estado', (
      tester,
    ) async {
      await abrir(tester);

      expect(find.byType(AuthScaffold), findsOneWidget);
      expect(find.text('AYUTTHAYA CAMP'), findsOneWidget);
      expect(find.text('MUAY THAI & FITNESS'), findsOneWidget);
      expect(find.text('INICIAR SESIÓN'), findsOneWidget);
      // Etiquetas siempre visibles.
      expect(find.text('EMAIL'), findsOneWidget);
      expect(find.text('CONTRASEÑA'), findsOneWidget);
      expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
      expect(find.text('INGRESAR'), findsOneWidget);
      expect(find.text('¿No tienes cuenta?'), findsOneWidget);
      expect(find.text('CREAR CUENTA NUEVA'), findsOneWidget);

      // El logo queda debajo de la barra de estado; el fondo no.
      expect(
        tester.getTopLeft(find.byType(AuthLogo)).dy,
        greaterThanOrEqualTo(44),
      );
      expect(tester.getTopLeft(find.byType(AuthBackground)).dy, 0);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('todo cabe sin desbordes ni textos recortados en 375 pt', (
      tester,
    ) async {
      await abrir(tester);
      _sinTextoRecortado(tester, 'INGRESAR');
      _sinTextoRecortado(tester, 'CREAR CUENTA NUEVA');
      _sinTextoRecortado(tester, 'INICIAR SESIÓN');
      // Cabe completo en un teléfono alto: sin scroll.
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(SingleChildScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(scroll.position.maxScrollExtent, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('en 320x568 no desborda y el pie es alcanzable con scroll', (
      tester,
    ) async {
      await abrir(tester, ancho: 320, alto: 568);
      final boton = find.text('CREAR CUENTA NUEVA');
      await tester.ensureVisible(boton);
      await tester.pumpAndSettle();
      expect(tester.getRect(boton).bottom, lessThanOrEqualTo(568));
      expect(tester.takeException(), isNull);
    });

    testWidgets('con el teclado abierto sigue sin desbordar', (tester) async {
      _telefono(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pumpWidget(_app(const LoginPage()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _escribir(tester, 'Contraseña', 'secreto');
      expect(tester.takeException(), isNull);
    });

    testWidgets('valida email y contraseña con los textos de siempre', (
      tester,
    ) async {
      final vm = await abrir(tester);
      await tester.tap(find.text('INGRESAR'));
      await tester.pump();

      expect(find.text('Ingresa tu email'), findsOneWidget);
      expect(find.text('Mínimo 6 caracteres'), findsOneWidget);
      expect(vm.intentos, isEmpty);

      await _escribir(tester, 'Email', 'ana@test.cl');
      await _escribir(tester, 'Contraseña', '12345');
      await tester.tap(find.text('INGRESAR'));
      await tester.pump();
      expect(find.text('Ingresa tu email'), findsNothing);
      expect(find.text('Mínimo 6 caracteres'), findsOneWidget);
      expect(vm.intentos, isEmpty);
    });

    testWidgets('el ojo muestra y oculta la contraseña', (tester) async {
      await abrir(tester);
      expect(_obscuro(tester, 'Contraseña'), isTrue);
      await tester.tap(find.byTooltip('Mostrar contraseña'));
      await tester.pump();
      expect(_obscuro(tester, 'Contraseña'), isFalse);
      await tester.tap(find.byTooltip('Ocultar contraseña'));
      await tester.pump();
      expect(_obscuro(tester, 'Contraseña'), isTrue);
    });

    testWidgets('los enlaces llevan a recuperar contraseña y a registro', (
      tester,
    ) async {
      await abrir(tester);
      await tester.tap(find.text('¿Olvidaste tu contraseña?'));
      await tester.pumpAndSettle();
      expect(find.text('PANTALLA_RECUPERAR'), findsOneWidget);

      Navigator.of(tester.element(find.text('PANTALLA_RECUPERAR'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('CREAR CUENTA NUEVA'));
      await tester.pumpAndSettle();
      expect(find.text('PANTALLA_REGISTRO'), findsOneWidget);
    });

    testWidgets('credenciales rechazadas: muestra el error del view model', (
      tester,
    ) async {
      final vm = _FakeAuthVM()
        ..loginOk = false
        ..mensajeError = 'Credenciales inválidas';
      await abrir(tester, vm: vm);
      await _escribir(tester, 'Email', 'ana@test.cl');
      await _escribir(tester, 'Contraseña', 'secreto1');
      await tester.tap(find.text('INGRESAR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(vm.intentos, ['ana@test.cl|secreto1']);
      expect(find.text('Credenciales inválidas'), findsOneWidget);
      // El botón vuelve a estar disponible.
      expect(find.text('INGRESAR'), findsOneWidget);
    });

    testWidgets('mientras ingresa: spinner y enlaces deshabilitados', (
      tester,
    ) async {
      final vm = _FakeAuthVM()
        ..loginOk = false
        ..mensajeError = 'Nope'
        ..compuerta = Completer<void>();
      await abrir(tester, vm: vm);
      await _escribir(tester, 'Email', 'ana@test.cl');
      await _escribir(tester, 'Contraseña', 'secreto1');
      await tester.tap(find.text('INGRESAR'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('INGRESAR'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(find.text('CREAR CUENTA NUEVA'), warnIfMissed: false);
      await tester.tap(find.text('¿Olvidaste tu contraseña?'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('PANTALLA_REGISTRO'), findsNothing);
      expect(find.text('PANTALLA_RECUPERAR'), findsNothing);

      vm.compuerta!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('INGRESAR'), findsOneWidget);
      expect(find.text('Nope'), findsOneWidget);
    });

    testWidgets('correo sin verificar: cierra sesión y abre la hoja inferior', (
      tester,
    ) async {
      final vm = _FakeAuthVM()..usuario = _FakeUser(verificado: false);
      await abrir(tester, vm: vm);
      await _escribir(tester, 'Email', 'ana@test.cl');
      await _escribir(tester, 'Contraseña', 'secreto1');
      await tester.tap(find.text('INGRESAR'));
      // Bajo la hoja el botón sigue en "cargando" (spinner): no se puede
      // usar pumpAndSettle.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(vm.cierres, 1);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(EmailNotVerifiedSheet), findsOneWidget);
      expect(find.text('VERIFICA TU CORREO'), findsOneWidget);
      expect(
        find.textContaining('Tu cuenta "ana@test.cl" aún no está verificada.'),
        findsOneWidget,
      );
      expect(find.text('REENVIAR VERIFICACIÓN'), findsOneWidget);

      await tester.tap(find.text('CERRAR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(EmailNotVerifiedSheet), findsNothing);
      // De vuelta en el login, listo para reintentar.
      expect(find.text('INGRESAR'), findsOneWidget);
    });
  });

  // =========================================================================
  group('RegisterPage', () {
    Future<void> abrir(
      WidgetTester tester,
      FirebaseFirestore db, {
      double ancho = 375,
      double alto = 812,
      bool esperar = true,
    }) async {
      _telefono(tester, ancho: ancho, alto: alto);
      await tester.pumpWidget(
        _app(
          RegisterPage(firestore: db),
          rutas: {'/login': (_) => _pantalla('PANTALLA_LOGIN')},
        ),
      );
      if (esperar) await tester.pumpAndSettle();
    }

    testWidgets('cargando escuelas y luego la lista con la primera elegida', (
      tester,
    ) async {
      final db = await _conEscuelas();
      await abrir(tester, db, esperar: false);

      // Primer cuadro: cargando.
      expect(find.text('Cargando escuelas...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      await tester.pumpAndSettle();
      expect(find.text('Cargando escuelas...'), findsNothing);
      expect(find.text('ESCUELA'), findsOneWidget);
      expect(find.text('Ayutthaya Camp Centro'), findsOneWidget);
      expect(find.text('CREAR CUENTA'), findsOneWidget);
    });

    testWidgets('estructura compacta: título, tarjeta y pie', (tester) async {
      await abrir(tester, await _conEscuelas());

      expect(find.text('ÚNETE A AYUTTHAYA'), findsOneWidget);
      expect(find.text('Crea tu cuenta de atleta'), findsOneWidget);
      for (final e in [
        'NOMBRE',
        'APELLIDO',
        'EMAIL',
        'CONFIRMAR EMAIL',
        'CONTRASEÑA',
        'CONFIRMAR CONTRASEÑA',
        'ESCUELA',
      ]) {
        expect(find.text(e), findsOneWidget, reason: 'falta la etiqueta $e');
      }
      expect(find.text('¿Ya tienes cuenta?'), findsOneWidget);
      expect(find.text('Inicia sesión'), findsOneWidget);
      // Nombre y apellido comparten fila.
      expect(
        tester.getTopLeft(_campo('Nombre')).dy,
        tester.getTopLeft(_campo('Apellido')).dy,
      );
      expect(
        tester.getTopLeft(find.byType(AuthLogo)).dy,
        greaterThanOrEqualTo(44),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('pide el sexo entre el email y la contraseña', (tester) async {
      await abrir(tester, await _conEscuelas());

      expect(find.text('SEXO'), findsOneWidget);
      expect(find.text('MUJER'), findsOneWidget);
      expect(find.text('HOMBRE'), findsOneWidget);
      expect(
        find.text(
          'Define qué clases puedes agendar. '
          'Las clases de Muay Ying son solo para mujeres.',
        ),
        findsOneWidget,
      );
      final ySexo = tester.getTopLeft(find.text('SEXO')).dy;
      expect(
        ySexo,
        greaterThan(tester.getTopLeft(_campo('Confirmar email')).dy),
      );
      expect(ySexo, lessThan(tester.getTopLeft(_campo('Contraseña')).dy));
    });

    testWidgets('sin sexo no deja crear la cuenta', (tester) async {
      await abrir(tester, await _conEscuelas(), alto: 1400);

      await tester.tap(find.text('CREAR CUENTA'));
      await tester.pumpAndSettle();

      expect(find.text('Elige una opción'), findsOneWidget);

      await tester.tap(find.text('MUJER'));
      await tester.pumpAndSettle();
      expect(find.text('Elige una opción'), findsNothing);
    });

    for (final ancho in [375.0, 320.0]) {
      testWidgets('lista de escuelas: sin desbordes ni recortes en $ancho pt', (
        tester,
      ) async {
        await abrir(tester, await _conEscuelas(), ancho: ancho, alto: 700);
        _sinTextoRecortado(tester, 'CREAR CUENTA');
        _sinTextoRecortado(tester, 'ÚNETE A AYUTTHAYA');
        expect(tester.takeException(), isNull);
      });

      testWidgets('error de escuelas: sin desbordes ni recortes en $ancho pt', (
        tester,
      ) async {
        final malo = _FirestoreIntermitente(FakeFirebaseFirestore());
        await abrir(tester, malo, ancho: ancho, alto: 700);
        await tester.ensureVisible(find.text('REINTENTAR'));
        _sinTextoRecortado(tester, 'REINTENTAR');
        expect(tester.takeException(), isNull);
      });

      testWidgets('sin escuelas: sin desbordes ni recortes en $ancho pt', (
        tester,
      ) async {
        await abrir(tester, FakeFirebaseFirestore(), ancho: ancho, alto: 700);
        await tester.ensureVisible(find.text('CREAR ESCUELAS DE EJEMPLO'));
        _sinTextoRecortado(tester, 'CREAR ESCUELAS DE EJEMPLO');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('los requisitos de contraseña se vuelven verdes al cumplirse', (
      tester,
    ) async {
      await abrir(tester, await _conEscuelas());
      int verdes() => find.byIcon(Icons.check_rounded).evaluate().length;

      expect(find.text('10+ caracteres'), findsOneWidget);
      expect(find.text('Mayúscula'), findsOneWidget);
      expect(find.text('Letras y números'), findsOneWidget);
      expect(verdes(), 0);

      await _escribir(tester, 'Contraseña', 'abcdefghi1');
      expect(verdes(), 2);
      await _escribir(tester, 'Contraseña', 'Abcdefghi1');
      expect(verdes(), 3);
      await _escribir(tester, 'Contraseña', 'Abc');
      expect(verdes(), 1);
    });

    testWidgets('enviar vacío muestra todos los errores y vuelve al primero', (
      tester,
    ) async {
      await abrir(tester, await _conEscuelas(), alto: 640);

      await _tocar(tester, find.text('CREAR CUENTA'));
      await tester.pumpAndSettle();

      expect(find.text('Campo requerido'), findsNWidgets(2));
      expect(find.text('Ingresa tu correo'), findsOneWidget);
      expect(find.text('Repite tu correo'), findsOneWidget);
      expect(find.text('Ingresa tu contraseña'), findsOneWidget);
      expect(find.text('Repite tu contraseña'), findsOneWidget);

      // El scroll lleva hasta el primer campo inválido (Nombre).
      final y = tester.getTopLeft(_campo('Nombre')).dy;
      expect(y, greaterThan(0));
      expect(y, lessThan(640 * 0.5));
    });

    testWidgets('enviar con un campo inválido hace scroll hasta ese campo', (
      tester,
    ) async {
      await abrir(tester, await _conEscuelas(), alto: 640);

      // Todo válido salvo el Nombre, que queda arriba.
      await _escribir(tester, 'Apellido', 'Pérez');
      await _escribir(tester, 'Email', 'juan@correo.cl');
      await _escribir(tester, 'Confirmar email', 'juan@correo.cl');
      await _escribir(tester, 'Contraseña', 'Abcdefghi1');
      await _escribir(tester, 'Confirmar contraseña', 'Abcdefghi1');

      // Con el botón a la vista, el Nombre queda fuera de pantalla.
      await _tocar(tester, find.text('CREAR CUENTA'));
      expect(tester.getTopLeft(_campo('Nombre')).dy, lessThan(0));
      await tester.pumpAndSettle();

      expect(find.text('Campo requerido'), findsOneWidget);
      final y = tester.getTopLeft(_campo('Nombre')).dy;
      // ensureVisible(alignment: 0.15): el campo queda cerca del 15% superior.
      expect(y, closeTo(640 * 0.15, 30));
    });

    testWidgets('al editar el email se revalida "Confirmar email"', (
      tester,
    ) async {
      await abrir(tester, await _conEscuelas());

      await _escribir(tester, 'Email', 'a@b.cl');
      await _escribir(tester, 'Confirmar email', 'x@b.cl');
      expect(find.text('Los correos no coinciden'), findsOneWidget);

      // Corregir el primero limpia el error del segundo sin tocarlo.
      await _escribir(tester, 'Email', 'x@b.cl');
      expect(find.text('Los correos no coinciden'), findsNothing);
    });

    testWidgets('al editar la contraseña se revalida "Confirmar contraseña"', (
      tester,
    ) async {
      await abrir(tester, await _conEscuelas());

      await _escribir(tester, 'Contraseña', 'Abcdefghi1');
      await _escribir(tester, 'Confirmar contraseña', 'Abcdefghi2');
      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);

      await _escribir(tester, 'Contraseña', 'Abcdefghi2');
      expect(find.text('Las contraseñas no coinciden'), findsNothing);
    });

    testWidgets('los ojos de ambas contraseñas funcionan por separado', (
      tester,
    ) async {
      await abrir(tester, await _conEscuelas());
      await tester.ensureVisible(_campo('Contraseña'));
      await tester.pump();
      expect(_obscuro(tester, 'Contraseña'), isTrue);
      expect(_obscuro(tester, 'Confirmar contraseña'), isTrue);

      await tester.tap(find.byTooltip('Mostrar contraseña').first);
      await tester.pump();
      expect(_obscuro(tester, 'Contraseña'), isFalse);
      expect(_obscuro(tester, 'Confirmar contraseña'), isTrue);
    });

    testWidgets('sin escuelas: ofrece crear de ejemplo y las carga', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      await abrir(tester, db);

      expect(find.text('No hay escuelas disponibles'), findsOneWidget);
      expect(
        find.text('Necesitas crear escuelas en Firestore primero.'),
        findsOneWidget,
      );

      await _tocar(tester, find.text('CREAR ESCUELAS DE EJEMPLO'));
      await tester.pumpAndSettle();

      expect((await db.collection('schools').get()).docs.length, 3);
      expect(find.text('No hay escuelas disponibles'), findsNothing);
      expect(find.text('Escuelas creadas exitosamente'), findsOneWidget);
      expect(find.textContaining('Ayutthaya Camp'), findsWidgets);
    });

    testWidgets('error al cargar: muestra el mensaje y Reintentar funciona', (
      tester,
    ) async {
      final inner = await _conEscuelas();
      final db = _FirestoreIntermitente(inner);
      await abrir(tester, db);

      expect(
        find.text('No se pudieron cargar las escuelas: Exception: sin red'),
        findsOneWidget,
      );

      db.falla = false;
      await _tocar(tester, find.text('REINTENTAR'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No se pudieron cargar'), findsNothing);
      expect(find.text('Ayutthaya Camp Centro'), findsOneWidget);
    });

    testWidgets('mientras carga las escuelas el botón muestra spinner', (
      tester,
    ) async {
      await abrir(tester, await _conEscuelas(), esperar: false);
      // Primer cuadro: las escuelas aún se están cargando.
      expect(find.text('CREAR CUENTA'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      await tester.pumpAndSettle();
      expect(find.text('CREAR CUENTA'), findsOneWidget);
    });

    testWidgets('"Inicia sesión" vuelve al login', (tester) async {
      await abrir(tester, await _conEscuelas());
      await _tocar(tester, find.text('Inicia sesión'));
      await tester.pumpAndSettle();
      expect(find.text('PANTALLA_LOGIN'), findsOneWidget);
    });
  });

  // =========================================================================
  group('ForgotPasswordPage', () {
    Future<List<String>> abrir(
      WidgetTester tester, {
      Future<void> Function(String)? envio,
      double ancho = 375,
      double alto = 812,
    }) async {
      _telefono(tester, ancho: ancho, alto: alto);
      final enviados = <String>[];
      await tester.pumpWidget(
        _app(
          ForgotPasswordPage(
            sendResetEmail:
                envio ??
                (e) async {
                  enviados.add(e);
                },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return enviados;
    }

    testWidgets('formulario con icono grande, título, campo y botón', (
      tester,
    ) async {
      await abrir(tester);
      expect(find.byIcon(Icons.mail_outline_rounded), findsWidgets);
      expect(find.text('¿OLVIDASTE TU CONTRASEÑA?'), findsOneWidget);
      expect(
        find.text(
          'No te preocupes: te enviaremos las instrucciones para recuperarla.',
        ),
        findsOneWidget,
      );
      expect(find.text('EMAIL'), findsOneWidget);
      expect(find.text('ENVIAR INSTRUCCIONES'), findsOneWidget);
      expect(find.text('Volver a iniciar sesión'), findsOneWidget);
      expect(find.byTooltip('Volver'), findsOneWidget);
      _sinTextoRecortado(tester, 'ENVIAR INSTRUCCIONES');
      expect(tester.takeException(), isNull);
    });

    testWidgets('valida el correo con los textos de siempre', (tester) async {
      final enviados = await abrir(tester);
      await tester.tap(find.text('ENVIAR INSTRUCCIONES'));
      await tester.pump();
      expect(find.text('Por favor ingresa tu email'), findsOneWidget);

      await _escribir(tester, 'Email', 'sin-arroba');
      await tester.tap(find.text('ENVIAR INSTRUCCIONES'));
      await tester.pump();
      expect(find.text('Email inválido'), findsOneWidget);
      expect(enviados, isEmpty);
    });

    testWidgets('envía, muestra el éxito y permite reintentar', (tester) async {
      final enviados = await abrir(tester);
      await _escribir(tester, 'Email', 'ana@test.cl');
      await tester.tap(find.text('ENVIAR INSTRUCCIONES'));
      await tester.pumpAndSettle();

      expect(enviados, ['ana@test.cl']);
      expect(find.text('¡EMAIL ENVIADO!'), findsOneWidget);
      expect(find.text('Revisa tu correo electrónico'), findsOneWidget);
      expect(find.text('PRÓXIMOS PASOS'), findsOneWidget);
      expect(find.text('Revisa tu bandeja de entrada'), findsOneWidget);
      expect(find.text('Haz clic en el enlace del correo'), findsOneWidget);
      expect(find.text('Crea una nueva contraseña segura'), findsOneWidget);
      expect(
        find.text('Inicia sesión con tu nueva contraseña'),
        findsOneWidget,
      );
      expect(
        find.text('Si no ves el email, revisa tu carpeta de spam.'),
        findsOneWidget,
      );
      expect(find.text('REGRESAR AL LOGIN'), findsOneWidget);
      _sinTextoRecortado(tester, 'REGRESAR AL LOGIN');

      // Reintentar vuelve al formulario con el correo ya escrito.
      await _tocar(tester, find.text('REINTENTAR'));
      await tester.pumpAndSettle();
      expect(find.text('ENVIAR INSTRUCCIONES'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(_campo('Email')).controller!.text,
        'ana@test.cl',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('el éxito no desborda en 320 pt', (tester) async {
      await abrir(tester, ancho: 320, alto: 568);
      await _escribir(tester, 'Email', 'ana@test.cl');
      await tester.tap(find.text('ENVIAR INSTRUCCIONES'));
      await tester.pumpAndSettle();
      expect(find.text('¡EMAIL ENVIADO!'), findsOneWidget);
      await tester.ensureVisible(find.text('REINTENTAR'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('error del servicio: snackbar con el mensaje, sin éxito', (
      tester,
    ) async {
      await abrir(
        tester,
        envio: (_) async => throw Exception('Email inválido'),
      );
      await _escribir(tester, 'Email', 'ana@test.cl');
      await tester.tap(find.text('ENVIAR INSTRUCCIONES'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Email inválido'), findsOneWidget);
      expect(find.text('¡EMAIL ENVIADO!'), findsNothing);
      // El botón queda disponible de nuevo.
      expect(find.text('ENVIAR INSTRUCCIONES'), findsOneWidget);
    });

    testWidgets('el botón del teclado también envía', (tester) async {
      final enviados = await abrir(tester);
      await _escribir(tester, 'Email', 'ana@test.cl');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(enviados, ['ana@test.cl']);
      expect(find.text('¡EMAIL ENVIADO!'), findsOneWidget);
    });

    testWidgets('mientras envía hay spinner y no se puede volver', (
      tester,
    ) async {
      final compuerta = Completer<void>();
      await abrir(tester, envio: (_) => compuerta.future);
      await _escribir(tester, 'Email', 'ana@test.cl');
      await tester.tap(find.text('ENVIAR INSTRUCCIONES'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('ENVIAR INSTRUCCIONES'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      compuerta.complete();
      await tester.pumpAndSettle();
      expect(find.text('¡EMAIL ENVIADO!'), findsOneWidget);
    });

    testWidgets('"Volver" y "Volver a iniciar sesión" regresan', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ForgotPasswordPage(sendResetEmail: (_) async {}),
                  ),
                ),
                child: const Text('ir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ir'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordPage), findsOneWidget);
      await tester.tap(find.byTooltip('Volver'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordPage), findsNothing);

      await tester.tap(find.text('ir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Volver a iniciar sesión'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordPage), findsNothing);
    });
  });

  // =========================================================================
  group('ForcePasswordChangePage', () {
    Future<_FakeAuthVM> abrir(
      WidgetTester tester, {
      _FakeAuthVM? vm,
      double ancho = 375,
      double alto = 812,
    }) async {
      _telefono(tester, ancho: ancho, alto: alto);
      final v = vm ?? _FakeAuthVM();
      await tester.pumpWidget(
        _app(const ForcePasswordChangePage(email: 'ana@test.cl'), vm: v),
      );
      await tester.pumpAndSettle();
      return v;
    }

    testWidgets('estructura: icono, título, campos, requisitos y botón', (
      tester,
    ) async {
      await abrir(tester);
      expect(find.byIcon(Icons.password_rounded), findsOneWidget);
      expect(find.text('CREA TU CONTRASEÑA'), findsOneWidget);
      expect(
        find.textContaining('Tu cuenta ana@test.cl fue creada con una '),
        findsOneWidget,
      );
      expect(find.text('NUEVA CONTRASEÑA'), findsOneWidget);
      expect(find.text('CONFIRMAR CONTRASEÑA'), findsOneWidget);
      expect(find.text('10+ caracteres'), findsOneWidget);
      expect(find.text('GUARDAR Y CONTINUAR'), findsOneWidget);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      _sinTextoRecortado(tester, 'GUARDAR Y CONTINUAR');
      expect(tester.takeException(), isNull);
    });

    testWidgets('no se puede retroceder (PopScope)', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const ForcePasswordChangePage(email: 'ana@test.cl'),
                  ),
                ),
                child: const Text('ir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ir'));
      await tester.pumpAndSettle();

      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ForcePasswordChangePage), findsOneWidget);
    });

    testWidgets('valida requisitos y coincidencia, y marca los chips', (
      tester,
    ) async {
      final vm = await abrir(tester);
      await tester.tap(find.text('GUARDAR Y CONTINUAR'));
      await tester.pump();
      expect(find.text('Ingresa tu contraseña'), findsOneWidget);
      expect(find.text('Repite tu contraseña'), findsOneWidget);

      await _escribir(tester, 'Nueva contraseña', 'abc');
      expect(find.text('Mínimo 10 caracteres'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);

      await _escribir(tester, 'Nueva contraseña', 'Abcdefghi1');
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(3));
      await _escribir(tester, 'Confirmar contraseña', 'Distinta1234');
      await tester.tap(find.text('GUARDAR Y CONTINUAR'));
      await tester.pump();
      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
      expect(vm.cambios, isEmpty);
    });

    testWidgets('contraseña débil rechazada por el servidor: mismo mensaje', (
      tester,
    ) async {
      final vm = _FakeAuthVM()
        ..errorAlCambiar = FirebaseAuthException(code: 'weak-password');
      await abrir(tester, vm: vm);
      await _escribir(tester, 'Nueva contraseña', 'Abcdefghi1');
      await _escribir(tester, 'Confirmar contraseña', 'Abcdefghi1');
      await tester.tap(find.text('GUARDAR Y CONTINUAR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(vm.cambios, ['Abcdefghi1']);
      expect(find.text('La contraseña es muy débil.'), findsOneWidget);
      expect(find.text('GUARDAR Y CONTINUAR'), findsOneWidget);
    });

    testWidgets('error inesperado: mensaje genérico', (tester) async {
      final vm = _FakeAuthVM()..errorAlCambiar = Exception('x');
      await abrir(tester, vm: vm);
      await _escribir(tester, 'Nueva contraseña', 'Abcdefghi1');
      await _escribir(tester, 'Confirmar contraseña', 'Abcdefghi1');
      await tester.tap(find.text('GUARDAR Y CONTINUAR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('No se pudo cambiar la contraseña. Intenta de nuevo.'),
        findsOneWidget,
      );
    });

    testWidgets('requires-recent-login muestra su mensaje', (tester) async {
      final vm = _FakeAuthVM()
        ..errorAlCambiar = FirebaseAuthException(code: 'requires-recent-login');
      await abrir(tester, vm: vm);
      await _escribir(tester, 'Nueva contraseña', 'Abcdefghi1');
      await _escribir(tester, 'Confirmar contraseña', 'Abcdefghi1');
      await tester.tap(find.text('GUARDAR Y CONTINUAR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text(
          'Por seguridad, vuelve a iniciar sesión e inténtalo de nuevo.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('"Cerrar sesión" cierra y lleva al login', (tester) async {
      final vm = await abrir(tester);
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(vm.cierres, 1);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(ForcePasswordChangePage), findsNothing);
    });

    testWidgets('sin desbordes en 320 pt', (tester) async {
      await abrir(tester, ancho: 320, alto: 568);
      await tester.ensureVisible(find.text('GUARDAR Y CONTINUAR'));
      expect(tester.takeException(), isNull);
    });
  });

  // =========================================================================
  group('EmailVerificationPage', () {
    Future<_FakeAuth> abrir(
      WidgetTester tester, {
      bool verificado = false,
      double ancho = 375,
      double alto = 812,
    }) async {
      _telefono(tester, ancho: ancho, alto: alto);
      final auth = _FakeAuth(_FakeUser(verificado: verificado));
      await tester.pumpWidget(
        _app(
          EmailVerificationPage(auth: auth),
          rutas: {
            '/dashboard': (_) => _pantalla('PANTALLA_DASHBOARD'),
            '/login': (_) => _pantalla('PANTALLA_LOGIN'),
          },
        ),
      );
      await tester.pumpAndSettle();
      return auth;
    }

    testWidgets('misma estructura: icono, título, correo, pasos y botones', (
      tester,
    ) async {
      await abrir(tester);
      expect(find.byIcon(Icons.mark_email_unread_outlined), findsOneWidget);
      expect(find.text('VERIFICA TU EMAIL'), findsOneWidget);
      expect(
        find.text('Hemos enviado un correo de verificación a:'),
        findsOneWidget,
      );
      expect(find.text('ana@test.cl'), findsOneWidget);
      expect(find.text('INSTRUCCIONES'), findsOneWidget);
      expect(
        find.text('Regresa aquí y presiona "Ya verifiqué"'),
        findsOneWidget,
      );
      expect(find.text('YA VERIFIQUÉ MI EMAIL'), findsOneWidget);
      expect(find.text('REENVIAR EMAIL DE VERIFICACIÓN'), findsOneWidget);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      _sinTextoRecortado(tester, 'YA VERIFIQUÉ MI EMAIL');
      _sinTextoRecortado(tester, 'REENVIAR EMAIL DE VERIFICACIÓN');
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin desbordes ni recortes en 320 pt', (tester) async {
      await abrir(tester, ancho: 320, alto: 568);
      await tester.ensureVisible(find.text('Cerrar sesión'));
      _sinTextoRecortado(tester, 'REENVIAR EMAIL DE VERIFICACIÓN');
      expect(tester.takeException(), isNull);
    });

    testWidgets('aún sin verificar: recarga y avisa', (tester) async {
      final auth = await abrir(tester);
      await tester.tap(find.text('YA VERIFIQUÉ MI EMAIL'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect((auth.usuario as _FakeUser).recargas, 1);
      expect(
        find.text('Email aún no verificado. Revisa tu correo.'),
        findsOneWidget,
      );
      expect(find.text('PANTALLA_DASHBOARD'), findsNothing);
    });

    testWidgets('verificado: avisa y va al dashboard', (tester) async {
      await abrir(tester, verificado: true);
      await tester.tap(find.text('YA VERIFIQUÉ MI EMAIL'));
      await tester.pumpAndSettle();
      expect(find.text('PANTALLA_DASHBOARD'), findsOneWidget);
    });

    testWidgets('cerrar sesión: sale y va al login', (tester) async {
      final auth = await abrir(tester);
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(auth.cierres, 1);
      expect(find.text('PANTALLA_LOGIN'), findsOneWidget);
    });
  });

  // =========================================================================
  group('BetaSignupPage', () {
    Future<List<String>> abrir(
      WidgetTester tester, {
      required Future<Map<String, dynamic>> Function(String) llamada,
      double ancho = 375,
      double alto = 812,
    }) async {
      _telefono(tester, ancho: ancho, alto: alto);
      final correos = <String>[];
      await tester.pumpWidget(
        _app(
          BetaSignupPage(
            joinBeta: (e) {
              correos.add(e);
              return llamada(e);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return correos;
    }

    testWidgets('muestra marca, título, campo y botón', (tester) async {
      await abrir(tester, llamada: (_) async => {});
      expect(find.text('AYUTTHAYA CAMP'), findsOneWidget);
      expect(find.text('INSCRIBIRME EN LA BETA'), findsOneWidget);
      expect(
        find.text(
          'Déjanos tu correo y te enviaremos el link para descargar la app de Android.',
        ),
        findsOneWidget,
      );
      expect(find.text('EMAIL'), findsOneWidget);
      expect(find.text('INSCRIBIRME'), findsOneWidget);
      _sinTextoRecortado(tester, 'INSCRIBIRME EN LA BETA');
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin desbordes en 320 pt', (tester) async {
      await abrir(tester, ancho: 320, alto: 568, llamada: (_) async => {});
      expect(tester.takeException(), isNull);
    });

    testWidgets('valida el correo', (tester) async {
      final correos = await abrir(tester, llamada: (_) async => {});
      await tester.tap(find.text('INSCRIBIRME'));
      await tester.pump();
      expect(find.text('Ingresa tu correo'), findsOneWidget);

      await _escribir(tester, 'Email', 'no-es-correo');
      await tester.tap(find.text('INSCRIBIRME'));
      await tester.pump();
      expect(find.text('Ingresa un correo válido'), findsOneWidget);
      expect(correos, isEmpty);
    });

    testWidgets('éxito con links: hoja inferior y luego la tarjeta de éxito', (
      tester,
    ) async {
      final correos = await abrir(
        tester,
        llamada: (_) async => {
          'success': true,
          'message': 'ok',
          'inviteUrl': 'https://beta.test/invite',
          'groupUrl': 'https://grupo.test/g',
        },
      );
      await _escribir(tester, 'Email', '  Ana@Test.CL ');
      await tester.tap(find.text('INSCRIBIRME'));
      await tester.pumpAndSettle();

      expect(correos, ['ana@test.cl']);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BetaInviteSheet), findsOneWidget);
      expect(find.text('https://grupo.test/g'), findsOneWidget);
      expect(find.text('https://beta.test/invite'), findsOneWidget);

      await tester.tap(find.text('CERRAR'));
      await tester.pumpAndSettle();
      expect(find.byType(BetaInviteSheet), findsNothing);
      // Detrás queda la tarjeta de éxito en lugar del formulario.
      expect(find.text('¡YA ESTÁS INSCRITO!'), findsOneWidget);
      expect(
        find.textContaining('Tu acceso se habilita dentro de las próximas 24'),
        findsOneWidget,
      );
      expect(find.text('INSCRIBIRME'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('éxito sin links: snackbar con el mensaje del servidor', (
      tester,
    ) async {
      await abrir(
        tester,
        llamada: (_) async => {
          'success': true,
          'message': 'Listo, revisa tu correo',
        },
      );
      await _escribir(tester, 'Email', 'ana@test.cl');
      await tester.tap(find.text('INSCRIBIRME'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Listo, revisa tu correo'), findsOneWidget);
      expect(find.text('¡YA ESTÁS INSCRITO!'), findsOneWidget);
    });

    testWidgets('el servidor responde success=false: mensaje o por defecto', (
      tester,
    ) async {
      await abrir(
        tester,
        llamada: (_) async => {'success': false, 'message': ''},
      );
      await _escribir(tester, 'Email', 'ana@test.cl');
      await tester.tap(find.text('INSCRIBIRME'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('No se pudo inscribir'), findsOneWidget);
      expect(find.text('INSCRIBIRME'), findsOneWidget);
    });

    testWidgets('errores de la función se traducen igual que antes', (
      tester,
    ) async {
      await abrir(
        tester,
        llamada: (_) async => throw FirebaseFunctionsException(
          message: 'x',
          code: 'resource-exhausted',
        ),
      );
      await _escribir(tester, 'Email', 'ana@test.cl');
      await tester.tap(find.text('INSCRIBIRME'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('Demasiadas solicitudes, inténtalo más tarde'),
        findsOneWidget,
      );
    });

    testWidgets('error inesperado: mensaje de conexión', (tester) async {
      await abrir(tester, llamada: (_) async => throw Exception('boom'));
      await _escribir(tester, 'Email', 'ana@test.cl');
      await tester.tap(find.text('INSCRIBIRME'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('Error de conexión. Intenta nuevamente.'),
        findsOneWidget,
      );
    });
  });

  // =========================================================================
  group('CompletarSexoPage', () {
    testWidgets('explica, ofrece las dos opciones y no deja volver atrás', (
      tester,
    ) async {
      _telefono(tester);
      final vm = _FakeAuthVM()..pideSexo = true;
      await tester.pumpWidget(_app(const CompletarSexoPage(), vm: vm));
      await tester.pumpAndSettle();

      expect(find.text('UN DATO MÁS'), findsOneWidget);
      expect(find.text('SEXO'), findsOneWidget);
      expect(find.text('MUJER'), findsOneWidget);
      expect(find.text('HOMBRE'), findsOneWidget);
      expect(find.text('GUARDAR Y CONTINUAR'), findsOneWidget);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    });

    testWidgets('sin elegir no guarda; al elegir guarda y sigue', (
      tester,
    ) async {
      _telefono(tester);
      final vm = _FakeAuthVM()..pideSexo = true;
      await tester.pumpWidget(_app(const CompletarSexoPage(), vm: vm));
      await tester.pumpAndSettle();

      await tester.tap(find.text('GUARDAR Y CONTINUAR'));
      await tester.pumpAndSettle();
      expect(find.text('Elige una opción'), findsOneWidget);
      expect(vm.sexosGuardados, isEmpty);

      await tester.tap(find.text('MUJER'));
      await tester.pump();
      await tester.tap(find.text('GUARDAR Y CONTINUAR'));
      await tester.pumpAndSettle();
      expect(vm.sexosGuardados, [SexoAlumno.mujer]);
      expect(tester.takeException(), isNull);
    });
  });
}
