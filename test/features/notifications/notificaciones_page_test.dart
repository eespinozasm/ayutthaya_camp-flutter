import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/viewmodels/announcement_viewmodel.dart';
import 'package:ayutthaya_camp/features/announcements/services/announcement_service.dart';
import 'package:ayutthaya_camp/features/notifications/notificaciones_service.dart';
import 'package:ayutthaya_camp/features/notifications/presentation/admin_notificaciones.dart';
import 'package:ayutthaya_camp/features/notifications/presentation/alumno_notificaciones.dart';

import '../admin/perfil/admin_perfil_test_fonts.dart';

Future<void> _reserva(
  FakeFirebaseFirestore db, {
  required String alumno,
  String instructor = 'Felipe Román',
  String status = 'confirmed',
  Duration hace = const Duration(minutes: 10),
}) {
  final now = DateTime.now();
  return db.collection('bookings').add({
    'userId': 'uid-$alumno',
    'userName': alumno,
    'userEmail': 'a@test.cl',
    'scheduleId': 's1',
    'scheduleTime': '19:00',
    'scheduleType': 'Muay Thai',
    'instructor': instructor,
    'classDate': Timestamp.fromDate(DateTime(now.year, now.month, now.day)),
    'status': status,
    'createdAt': Timestamp.fromDate(now.subtract(hace)),
  });
}

Future<void> _aviso(
  FakeFirebaseFirestore db,
  String titulo, {
  bool activo = true,
  Duration hace = const Duration(hours: 1),
}) => db.collection('announcements').add({
  'title': titulo,
  'message': 'Mensaje de $titulo',
  'type': 'suspension',
  'active': activo,
  'createdAt': Timestamp.fromDate(DateTime.now().subtract(hace)),
  'createdBy': 'admin1',
  'authorName': 'admin',
});

Future<void> _pump(
  WidgetTester tester,
  FakeFirebaseFirestore db,
  Widget hijo,
) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider<AnnouncementViewModel>(
      create: (_) =>
          AnnouncementViewModel(service: AnnouncementService(firestore: db)),
      child: MaterialApp(home: hijo),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _enInicio(Widget campana) => Scaffold(
  backgroundColor: DashColors.bg,
  body: Center(child: campana),
);

int _contador(WidgetTester tester) =>
    tester.widget<DashRoundButton>(find.byType(DashRoundButton)).badge;

void main() {
  late FakeFirebaseFirestore db;
  late NotificacionesService service;

  setUpAll(cargarFuentesReales);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = FakeFirebaseFirestore();
    service = NotificacionesService(firestore: db);
  });

  group('campana del admin', () {
    testWidgets('cuenta las nuevas, las muestra y al volver queda en cero', (
      tester,
    ) async {
      await _reserva(db, alumno: 'Diego Merino');
      await _reserva(db, alumno: 'Alba Ñungo');
      await _pump(
        tester,
        db,
        _enInicio(AdminNotificacionesBell(uid: 'a1', service: service)),
      );
      expect(_contador(tester), 2);

      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.pumpAndSettle();
      expect(find.text('NOTIFICACIONES'), findsOneWidget);
      expect(find.text('Diego Merino se inscribió'), findsOneWidget);
      expect(find.text('Alba Ñungo se inscribió'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Nueva')), findsNWidgets(2));

      await tester.tap(find.byTooltip('Volver'));
      await tester.pumpAndSettle();
      expect(_contador(tester), 0);
    });

    testWidgets('lo visto se recuerda al volver a abrir la app', (
      tester,
    ) async {
      await _reserva(db, alumno: 'Diego Merino');
      await NotificacionesService.guardarVisto('admin_a1', DateTime.now());
      await _pump(
        tester,
        db,
        _enInicio(AdminNotificacionesBell(uid: 'a1', service: service)),
      );
      expect(_contador(tester), 0);
    });

    testWidgets('lo visto es por cuenta', (tester) async {
      await _reserva(db, alumno: 'Diego Merino');
      await NotificacionesService.guardarVisto('admin_a1', DateTime.now());
      await _pump(
        tester,
        db,
        _enInicio(AdminNotificacionesBell(uid: 'a2', service: service)),
      );
      expect(_contador(tester), 1);
    });

    testWidgets('con instructor propio no cuenta las clases de otros', (
      tester,
    ) async {
      await _reserva(db, alumno: 'Diego Merino');
      await _reserva(db, alumno: 'Alba Ñungo', instructor: 'Francisco Poveda');
      await _pump(
        tester,
        db,
        _enInicio(
          AdminNotificacionesBell(
            uid: 'a1',
            soloInstructor: 'Felipe Román',
            service: service,
          ),
        ),
      );
      expect(_contador(tester), 1);

      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.pumpAndSettle();
      expect(find.text('Inscripciones a tus clases'), findsOneWidget);
      expect(find.text('Diego Merino se inscribió'), findsOneWidget);
      expect(find.text('Alba Ñungo se inscribió'), findsNothing);
    });
  });

  group('AdminNotificacionesPage', () {
    testWidgets('marca las canceladas y agrupa por día', (tester) async {
      await _reserva(db, alumno: 'Diego Merino', status: 'cancelled');
      await _reserva(db, alumno: 'Alba Ñungo', hace: const Duration(days: 20));
      await _pump(tester, db, AdminNotificacionesPage(service: service));

      expect(find.text('CANCELÓ'), findsOneWidget);
      expect(find.byType(DashSectionHeader), findsNWidgets(2));
      expect(find.bySemanticsLabel(RegExp('Nueva')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('una reserva mal formada no rompe la lista', (tester) async {
      await db.collection('bookings').add({
        'createdAt': Timestamp.now(),
        'userName': 'Sin fecha de clase',
      });
      await _reserva(db, alumno: 'Diego Merino');
      await _pump(tester, db, AdminNotificacionesPage(service: service));

      expect(find.text('Diego Merino se inscribió'), findsOneWidget);
    });

    testWidgets('vacío', (tester) async {
      await _pump(tester, db, AdminNotificacionesPage(service: service));
      expect(find.text('SIN INSCRIPCIONES'), findsOneWidget);
    });
  });

  group('campana del alumno', () {
    testWidgets('cuenta y muestra los avisos vigentes del admin', (
      tester,
    ) async {
      await _aviso(db, 'Clase de las 07:00 suspendida');
      await _aviso(db, 'Aviso retirado', activo: false);
      await _pump(tester, db, _enInicio(AlumnoNotificacionesBell(uid: 'u1')));
      expect(_contador(tester), 1);

      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.pumpAndSettle();
      expect(find.text('Clase de las 07:00 suspendida'), findsOneWidget);
      expect(find.text('Aviso retirado'), findsNothing);

      await tester.tap(find.byTooltip('Volver'));
      await tester.pumpAndSettle();
      expect(_contador(tester), 0);
    });

    testWidgets('muestra también los descartados del banner', (tester) async {
      await _aviso(db, 'Feriado');
      final id = (await db.collection('announcements').get()).docs.single.id;
      SharedPreferences.setMockInitialValues({
        'dismissed_announcement_ids': [id],
      });
      await _pump(tester, db, const AlumnoNotificacionesPage());
      expect(find.text('Feriado'), findsOneWidget);
    });

    testWidgets('vacío', (tester) async {
      await _pump(tester, db, const AlumnoNotificacionesPage());
      expect(find.text('SIN AVISOS'), findsOneWidget);
    });
  });
}
