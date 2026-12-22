import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/viewmodels/announcement_viewmodel.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/widgets/announcements_banner.dart';
import 'package:ayutthaya_camp/features/announcements/services/announcement_service.dart';

import '../../admin/perfil/admin_perfil_test_fonts.dart';

const _clave = 'dismissed_announcement_ids';

Future<String> _sembrar(
  FakeFirebaseFirestore firestore, {
  required String title,
  String message = 'Mensaje',
  String type = 'general',
  bool active = true,
  required DateTime fecha,
}) async {
  final doc = await firestore.collection('announcements').add({
    'title': title,
    'message': message,
    'type': type,
    'active': active,
    'createdAt': Timestamp.fromDate(fecha),
    'createdBy': 'u1',
    'authorName': 'admin',
  });
  return doc.id;
}

Future<void> _abrir(
  WidgetTester tester,
  FakeFirebaseFirestore firestore,
) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AnnouncementViewModel>(
      create: (_) => AnnouncementViewModel(
        service: AnnouncementService(firestore: firestore),
      ),
      child: const MaterialApp(
        home: Scaffold(
          backgroundColor: DashColors.bg,
          body: SingleChildScrollView(
            padding: EdgeInsets.all(18),
            child: AnnouncementsBanner(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await cargarFuentesReales();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('muestra solo los anuncios activos con su título y mensaje', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final firestore = FakeFirebaseFirestore();
    await _sembrar(
      firestore,
      title: 'Clase suspendida',
      message: 'Hoy no hay clase',
      type: 'suspension',
      fecha: DateTime(2026, 12, 20),
    );
    await _sembrar(
      firestore,
      title: 'Anuncio viejo',
      active: false,
      fecha: DateTime(2026, 12, 19),
    );
    await _abrir(tester, firestore);

    expect(find.text('Clase suspendida'), findsOneWidget);
    expect(find.text('Hoy no hay clase'), findsOneWidget);
    expect(find.text('Anuncio viejo'), findsNothing);
    expect(find.byTooltip('Descartar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cada tipo usa su icono y color (naranja, rojo, verde)', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await _sembrar(
      firestore,
      title: 'A',
      type: 'general',
      fecha: DateTime(2026, 12, 20),
    );
    await _sembrar(
      firestore,
      title: 'B',
      type: 'suspension',
      fecha: DateTime(2026, 12, 19),
    );
    await _sembrar(
      firestore,
      title: 'C',
      type: 'producto',
      fecha: DateTime(2026, 12, 18),
    );
    // Un tipo desconocido se ve como aviso.
    await _sembrar(
      firestore,
      title: 'D',
      type: 'raro',
      fecha: DateTime(2026, 12, 17),
    );
    await _abrir(tester, firestore);

    Color colorDe(IconData icono, String titulo) {
      final tarjeta = find.ancestor(
        of: find.text(titulo),
        matching: find.byType(AnnouncementCardView),
      );
      return tester
          .widget<Icon>(
            find.descendant(of: tarjeta, matching: find.byIcon(icono)),
          )
          .color!;
    }

    expect(colorDe(Icons.campaign, 'A'), DashColors.orange);
    expect(colorDe(Icons.event_busy, 'B'), DashColors.red);
    expect(colorDe(Icons.local_offer, 'C'), DashColors.green);
    expect(colorDe(Icons.campaign, 'D'), DashColors.orange);
  });

  testWidgets('descartar oculta el anuncio y lo recuerda en el dispositivo', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    final idA = await _sembrar(
      firestore,
      title: 'Primero',
      fecha: DateTime(2026, 12, 20),
    );
    await _sembrar(firestore, title: 'Segundo', fecha: DateTime(2026, 12, 19));
    await _abrir(tester, firestore);
    expect(find.byTooltip('Descartar'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Descartar').first);
    await tester.pumpAndSettle();

    expect(find.text('Primero'), findsNothing);
    expect(find.text('Segundo'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(_clave), [idA]);
  });

  testWidgets('un anuncio descartado antes no vuelve a mostrarse', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    final id = await _sembrar(
      firestore,
      title: 'Ya visto',
      fecha: DateTime(2026, 12, 20),
    );
    await _sembrar(firestore, title: 'Nuevo', fecha: DateTime(2026, 12, 21));
    SharedPreferences.setMockInitialValues({
      _clave: [id],
    });
    await _abrir(tester, firestore);

    expect(find.text('Ya visto'), findsNothing);
    expect(find.text('Nuevo'), findsOneWidget);
  });

  testWidgets('sin anuncios activos no ocupa espacio', (tester) async {
    await _abrir(tester, FakeFirebaseFirestore());

    expect(find.byType(AnnouncementCardView), findsNothing);
    expect(tester.getSize(find.byType(AnnouncementsBanner)).height, 0);
  });

  testWidgets('un mensaje largo no desborda en 320 pt', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final firestore = FakeFirebaseFirestore();
    await _sembrar(
      firestore,
      title: 'Un título largo ' * 4,
      message: 'Un mensaje bastante largo ' * 12,
      type: 'producto',
      fecha: DateTime(2026, 12, 20),
    );
    await _abrir(tester, firestore);

    expect(find.byType(AnnouncementCardView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la tarjeta sin onDismiss (vista previa) no muestra la X', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AnnouncementCardView(
            title: 'Hola',
            message: 'Mundo',
            type: 'general',
          ),
        ),
      ),
    );

    expect(find.text('Hola'), findsOneWidget);
    expect(find.byTooltip('Descartar'), findsNothing);
  });
}
