import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/coach_tour.dart';
import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_create_admin_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_perfil_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_qr_codes_page.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_perfil_common.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/pages/admin_announcements_page.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/viewmodels/announcement_viewmodel.dart';
import 'package:ayutthaya_camp/features/announcements/services/announcement_service.dart';
import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';

import 'admin_perfil_test_fonts.dart';

class _FakeUser extends Fake implements User {
  final String? _displayName;
  final String? _email;

  _FakeUser({String? displayName, String? email})
    : _displayName = displayName,
      _email = email;

  @override
  String get uid => 'admin1';

  @override
  String? get displayName => _displayName;

  @override
  String? get email => _email;
}

class _FakeAuthViewModel extends Fake implements AuthViewModel {
  final User? user;
  int logouts = 0;

  @override
  final bool canSwitchView;

  _FakeAuthViewModel(this.user, {this.canSwitchView = false});

  @override
  User? get currentUser => user;

  @override
  Future<void> logout() async {
    logouts++;
  }
}

/// Registra las rutas que se empujan sin construirlas.
class _Observador extends NavigatorObserver {
  final empujadas = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    empujadas.add(route);
  }
}

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(
  _FakeAuthViewModel auth, {
  NavigatorObserver? observer,
  double paddingInferior = 0,
}) {
  final firestore = FakeFirebaseFirestore();
  return MultiProvider(
    providers: [
      Provider<AuthViewModel>.value(value: auth),
      ChangeNotifierProvider<AnnouncementViewModel>(
        create: (_) => AnnouncementViewModel(
          service: AnnouncementService(firestore: firestore),
        ),
      ),
    ],
    child: MaterialApp(
      navigatorObservers: [?observer],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(padding: EdgeInsets.only(bottom: paddingInferior)),
        child: child!,
      ),
      routes: {'/login': (_) => const Scaffold(body: Text('PANTALLA LOGIN'))},
      home: const AdminPerfilPage(),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // El fake de AuthViewModel no es un ChangeNotifier real.
    Provider.debugCheckInvalidValueType = null;
    await cargarFuentesReales();
  });

  testWidgets('muestra identidad y los tres accesos sin overflow en 375 pt', (
    tester,
  ) async {
    _telefono(tester);
    final auth = _FakeAuthViewModel(
      _FakeUser(displayName: 'Camila Rojas', email: 'camila@ayutthaya.cl'),
    );
    await tester.pumpWidget(_app(auth));

    expect(find.text('PERFIL'), findsOneWidget);
    expect(find.text('Panel de administración'), findsOneWidget);
    expect(find.text('C'), findsOneWidget); // inicial del correo
    expect(find.text('CAMILA ROJAS'), findsOneWidget);
    expect(find.text('camila@ayutthaya.cl'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AdminChip),
        matching: find.text('ADMINISTRADOR'),
      ),
      findsOneWidget,
    );
    expect(find.text('Anuncios a alumnos'), findsOneWidget);
    expect(find.text('Código QR del gimnasio'), findsOneWidget);
    expect(find.text('Crear administrador'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
    expect(find.text('Ver como alumno'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Ver como alumno" solo si la cuenta también es de alumno', (
    tester,
  ) async {
    _telefono(tester);
    await tester.pumpWidget(
      _app(
        _FakeAuthViewModel(
          _FakeUser(displayName: 'Felipe Román', email: 'felipe@a.cl'),
          canSwitchView: true,
        ),
      ),
    );
    expect(find.text('Ver como alumno'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ajustes repite el recorrido desde el inicio', (tester) async {
    _telefono(tester);
    var irAlInicio = 0;
    final host = GlobalKey<TourHostState>();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthViewModel>.value(value: _FakeAuthViewModel(_FakeUser())),
        ],
        child: MaterialApp(
          home: TourHost(
            key: host,
            pasos: const [
              TourStep(objetivo: 'x', titulo: 'Bienvenida', texto: 'Texto'),
            ],
            yaVisto: () async => true,
            alTerminar: ({required saltado}) async {},
            antesDeRepetir: () => irAlInicio++,
            child: const Column(
              children: [
                TourTarget(id: 'x', child: SizedBox(height: 40, width: 40)),
                Expanded(child: AdminPerfilPage()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(host.currentState!.activo, isFalse);

    await tester.ensureVisible(find.text('Repetir recorrido'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repetir recorrido'));
    await tester.pumpAndSettle();

    expect(irAlInicio, 1);
    expect(find.text('Bienvenida'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin displayName ni correo usa "Administrador" y la "A"', (
    tester,
  ) async {
    _telefono(tester);
    await tester.pumpWidget(_app(_FakeAuthViewModel(_FakeUser())));

    expect(find.text('A'), findsOneWidget);
    // El nombre y el chip de rol dicen "Administrador".
    expect(find.text('ADMINISTRADOR'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('layout sin overflow con un nombre muy largo', (tester) async {
    _telefono(tester);
    await tester.pumpWidget(
      _app(
        _FakeAuthViewModel(
          _FakeUser(
            displayName: 'Maria de los Angeles Fernandez Contreras Soto',
            email: 'maria.de.los.angeles.fernandez.contreras@correo-largo.cl',
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  group('accesos', () {
    Future<void> tocarYVerRuta(
      WidgetTester tester,
      String texto,
      bool Function(Widget) esEsperada,
    ) async {
      _telefono(tester);
      final observer = _Observador();
      await tester.pumpWidget(
        _app(_FakeAuthViewModel(_FakeUser()), observer: observer),
      );
      observer.empujadas.clear();

      await tester.tap(find.text(texto));
      // Sin pump: se comprueba la ruta empujada sin construir la pantalla
      // destino (algunas leen FirebaseFirestore.instance).
      expect(observer.empujadas, hasLength(1));
      final ruta = observer.empujadas.single as MaterialPageRoute;
      final destino = ruta.builder(tester.element(find.byType(Scaffold)));
      expect(esEsperada(destino), isTrue);
    }

    testWidgets('Anuncios a alumnos abre AdminAnnouncementsPage', (
      tester,
    ) async {
      await tocarYVerRuta(
        tester,
        'Anuncios a alumnos',
        (w) => w is AdminAnnouncementsPage,
      );
    });

    testWidgets('Código QR del gimnasio abre AdminQRCodesPage', (tester) async {
      await tocarYVerRuta(
        tester,
        'Código QR del gimnasio',
        (w) => w is AdminQRCodesPage,
      );
    });

    testWidgets('Crear administrador abre AdminCreateAdminPage', (
      tester,
    ) async {
      await tocarYVerRuta(
        tester,
        'Crear administrador',
        (w) => w is AdminCreateAdminPage,
      );
    });
  });

  group('cerrar sesión', () {
    Finder botonSheet(String etiqueta) => find.descendant(
      of: find.byType(AdminFitButton),
      matching: find.text(etiqueta),
    );

    testWidgets('pide confirmación en una hoja inferior y Cancelar no cierra', (
      tester,
    ) async {
      _telefono(tester);
      final auth = _FakeAuthViewModel(_FakeUser());
      await tester.pumpWidget(_app(auth));

      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(
        find.text('¿Estás seguro de que deseas cerrar sesión?'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(botonSheet('CANCELAR'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(auth.logouts, 0);
      expect(find.text('PANTALLA LOGIN'), findsNothing);
    });

    testWidgets('confirmar cierra sesión y navega a /login', (tester) async {
      _telefono(tester);
      final auth = _FakeAuthViewModel(_FakeUser());
      await tester.pumpWidget(_app(auth));

      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(botonSheet('CERRAR SESIÓN'));
      await tester.pumpAndSettle();

      expect(auth.logouts, 1);
      expect(find.text('PANTALLA LOGIN'), findsOneWidget);
    });
  });

  testWidgets('deja espacio final para la barra inferior flotante', (
    tester,
  ) async {
    // Teléfono bajo, para que el contenido haga scroll, con 90 pt de barra.
    _telefono(tester, alto: 520);
    await tester.pumpWidget(
      _app(_FakeAuthViewModel(_FakeUser(email: 'a@b.cl')), paddingInferior: 90),
    );

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();

    final baseLogout = tester.getBottomLeft(find.text('Cerrar sesión')).dy;
    expect(baseLogout, lessThanOrEqualTo(520 - 90));
    expect(tester.takeException(), isNull);
  });
}
