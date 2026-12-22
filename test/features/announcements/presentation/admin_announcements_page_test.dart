import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/pages/admin_announcements_page.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/viewmodels/announcement_viewmodel.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/widgets/admin_ann_widgets.dart';
import 'package:ayutthaya_camp/features/announcements/services/announcement_service.dart';
import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';

import '../../admin/perfil/admin_perfil_test_fonts.dart';

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'admin1';

  @override
  String? get displayName => 'Exequiel Admin';

  @override
  String? get email => 'admin@ayutthaya.cl';
}

class _FakeAuthViewModel extends Fake implements AuthViewModel {
  @override
  User? get currentUser => _FakeUser();
}

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _sembrar(
  FakeFirebaseFirestore firestore, {
  required String title,
  String message = 'Mensaje',
  String type = 'general',
  bool active = true,
  required DateTime fecha,
  String author = 'admin',
}) {
  return firestore.collection('announcements').add({
    'title': title,
    'message': message,
    'type': type,
    'active': active,
    'createdAt': Timestamp.fromDate(fecha),
    'createdBy': 'u1',
    'authorName': author,
  });
}

Future<void> _abrir(
  WidgetTester tester,
  FakeFirebaseFirestore firestore,
) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<AuthViewModel>.value(value: _FakeAuthViewModel()),
        ChangeNotifierProvider<AnnouncementViewModel>(
          create: (_) => AnnouncementViewModel(
            service: AnnouncementService(firestore: firestore),
          ),
        ),
      ],
      child: const MaterialApp(home: AdminAnnouncementsPage()),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

/// Toca "Publicar y notificar" y espera a que termine.
Future<void> _publicar(WidgetTester tester) async {
  await tester.ensureVisible(find.textContaining('PUBLICAR'));
  await tester.tap(find.textContaining('PUBLICAR'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Provider.debugCheckInvalidValueType = null;
    await cargarFuentesReales();
  });

  testWidgets('muestra encabezado, selector de tipo y campos con contador', (
    tester,
  ) async {
    _telefono(tester);
    await _abrir(tester, FakeFirebaseFirestore());

    expect(find.text('ANUNCIOS'), findsOneWidget);
    expect(find.text('Avisa a todos los alumnos'), findsOneWidget);
    expect(find.byTooltip('Volver'), findsOneWidget);
    // Los tipos son tarjetas con icono (no chips con emoji).
    expect(find.text('AVISO'), findsOneWidget);
    expect(find.text('SUSPENSIÓN'), findsOneWidget);
    expect(find.text('VENTA'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byIcon(Icons.campaign), findsWidgets);
    expect(find.byIcon(Icons.event_busy), findsOneWidget);
    expect(find.byIcon(Icons.local_offer), findsOneWidget);
    // Campos con etiqueta y contador.
    expect(find.text('TÍTULO'), findsOneWidget);
    expect(find.text('MENSAJE'), findsOneWidget);
    expect(find.text('0/60'), findsOneWidget);
    expect(find.text('0/300'), findsOneWidget);
    expect(find.text('ASÍ LO VERÁN'), findsOneWidget);
    expect(find.text('HISTORIAL'), findsOneWidget);
    expect(find.text('Aún no hay anuncios.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el título admite hasta 60 caracteres y el mensaje 300', (
    tester,
  ) async {
    _telefono(tester);
    await _abrir(tester, FakeFirebaseFirestore());

    await tester.enterText(_campo('TÍTULO'), 'x' * 80);
    await tester.enterText(_campo('MENSAJE'), 'y' * 400);
    await tester.pump();

    expect(find.text('60/60'), findsOneWidget);
    expect(find.text('300/300'), findsOneWidget);
  });

  testWidgets(
    'la vista previa se actualiza en vivo con tipo, título y mensaje',
    (tester) async {
      _telefono(tester);
      await _abrir(tester, FakeFirebaseFirestore());

      // Vacío: ejemplo atenuado.
      expect(find.text('Título del anuncio'), findsOneWidget);

      await tester.enterText(_campo('TÍTULO'), 'Clase suspendida');
      await tester.enterText(
        _campo('MENSAJE'),
        'Hoy no hay clase de las 07:00',
      );
      await tester.pump();

      final preview = find.byType(AdminAnnPreview);
      expect(
        find.descendant(of: preview, matching: find.text('Clase suspendida')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: preview,
          matching: find.text('Hoy no hay clase de las 07:00'),
        ),
        findsOneWidget,
      );
      expect(find.text('Título del anuncio'), findsNothing);
      // Aviso por defecto: icono naranja del banner.
      var icono = tester.widget<Icon>(
        find.descendant(of: preview, matching: find.byIcon(Icons.campaign)),
      );
      expect(icono.color, DashColors.orange);

      await tester.tap(find.text('SUSPENSIÓN'));
      await tester.pump();
      icono = tester.widget<Icon>(
        find.descendant(of: preview, matching: find.byIcon(Icons.event_busy)),
      );
      expect(icono.color, DashColors.red);

      await tester.tap(find.text('VENTA'));
      await tester.pump();
      icono = tester.widget<Icon>(
        find.descendant(of: preview, matching: find.byIcon(Icons.local_offer)),
      );
      expect(icono.color, DashColors.green);
    },
  );

  testWidgets('con campos vacíos muestra las validaciones y no publica', (
    tester,
  ) async {
    _telefono(tester);
    final firestore = FakeFirebaseFirestore();
    await _abrir(tester, firestore);

    await _publicar(tester);

    expect(find.text('Ingresa un título'), findsOneWidget);
    expect(find.text('Ingresa el mensaje'), findsOneWidget);
    expect((await firestore.collection('announcements').get()).docs, isEmpty);
  });

  testWidgets(
    'publicar guarda el anuncio con el tipo elegido y limpia el form',
    (tester) async {
      _telefono(tester);
      final firestore = FakeFirebaseFirestore();
      await _abrir(tester, firestore);

      await tester.tap(find.text('SUSPENSIÓN'));
      await tester.enterText(_campo('TÍTULO'), '  Clase suspendida ');
      await tester.enterText(_campo('MENSAJE'), 'Nos vemos mañana');
      await tester.pump();
      await _publicar(tester);

      final docs = (await firestore.collection('announcements').get()).docs;
      expect(docs, hasLength(1));
      final data = docs.single.data();
      expect(data['title'], 'Clase suspendida');
      expect(data['message'], 'Nos vemos mañana');
      expect(data['type'], 'suspension');
      expect(data['active'], true);
      expect(data['createdBy'], 'admin1');
      expect(data['authorName'], 'Exequiel Admin');

      expect(
        find.text('Anuncio publicado y enviado a los alumnos'),
        findsOneWidget,
      );
      // Formulario y tipo vuelven a su estado inicial.
      expect(
        tester.widget<TextFormField>(_campo('TÍTULO')).controller!.text,
        '',
      );
      expect(
        tester.widget<TextFormField>(_campo('MENSAJE')).controller!.text,
        '',
      );
      expect(find.text('Título del anuncio'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('el historial muestra tipo, estado y autor de cada anuncio', (
    tester,
  ) async {
    _telefono(tester);
    final firestore = FakeFirebaseFirestore();
    await _sembrar(
      firestore,
      title: 'Feriado: horario de sábado',
      message: 'El viernes se atiende con horario de sábado',
      type: 'suspension',
      active: false,
      fecha: DateTime(2026, 12, 18),
    );
    await _sembrar(
      firestore,
      title: 'Nueva indumentaria disponible',
      type: 'producto',
      fecha: DateTime(2026, 12, 15),
    );
    await _abrir(tester, firestore);

    expect(find.text('Feriado: horario de sábado'), findsOneWidget);
    expect(find.text('Nueva indumentaria disponible'), findsOneWidget);
    expect(find.text('admin · 18/12/2026'), findsOneWidget);
    expect(find.text('admin · 15/12/2026'), findsOneWidget);
    expect(find.text('INACTIVO'), findsOneWidget);
    expect(find.text('ACTIVO'), findsOneWidget);
    expect(find.text('Aún no hay anuncios.'), findsNothing);

    // Barra de color por tipo.
    final tarjetas = find.byType(AdminAnnHistoryCard);
    expect(tarjetas, findsNWidgets(2));
    Color colorDeBarra(Finder tarjeta) {
      final barra = tester.widget<Container>(
        find.descendant(
          of: tarjeta,
          matching: find.byKey(const ValueKey('admin_ann_color_bar')),
        ),
      );
      return barra.color!;
    }

    // El más reciente (18/12) va primero.
    expect(colorDeBarra(tarjetas.at(0)), DashColors.red);
    expect(colorDeBarra(tarjetas.at(1)), DashColors.green);

    // Solo el activo ofrece desactivar.
    expect(find.byTooltip('Desactivar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desactivar un anuncio activo lo marca inactivo sin confirmar', (
    tester,
  ) async {
    _telefono(tester);
    final firestore = FakeFirebaseFirestore();
    await _sembrar(
      firestore,
      title: 'Aviso vigente',
      fecha: DateTime(2026, 12, 15),
    );
    await _abrir(tester, firestore);

    await tester.tap(find.byTooltip('Desactivar'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    final doc = (await firestore.collection('announcements').get()).docs.single;
    expect(doc.data()['active'], false);
    expect(find.text('INACTIVO'), findsOneWidget);
    expect(find.byTooltip('Desactivar'), findsNothing);
  });

  testWidgets('el botón atrás cierra la pantalla', (tester) async {
    _telefono(tester);
    final firestore = FakeFirebaseFirestore();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthViewModel>.value(value: _FakeAuthViewModel()),
          ChangeNotifierProvider<AnnouncementViewModel>(
            create: (_) => AnnouncementViewModel(
              service: AnnouncementService(firestore: firestore),
            ),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AdminAnnouncementsPage(),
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
    expect(find.byType(AdminAnnouncementsPage), findsOneWidget);

    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminAnnouncementsPage), findsNothing);
  });

  testWidgets('el botón de publicar cabe en 320 pt y la página no desborda', (
    tester,
  ) async {
    _telefono(tester, ancho: 320, alto: 640);
    final firestore = FakeFirebaseFirestore();
    for (var i = 0; i < 4; i++) {
      await _sembrar(
        firestore,
        title: 'Anuncio con un título bastante largo número $i para probar',
        message: 'Un mensaje largo ' * 12,
        type: const ['general', 'suspension', 'producto', 'general'][i],
        fecha: DateTime(2026, 12, 10 + i),
        author: 'Un autor con un nombre largo',
      );
    }
    await _abrir(tester, firestore);

    expect(find.textContaining('PUBLICAR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
