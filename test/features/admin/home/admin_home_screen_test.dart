import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_home_logic.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_home_screen.dart';

// Lunes 21 de diciembre de 2026, 20:03.
final _ahora = DateTime(2026, 12, 21, 20, 3);

AdminClaseHoy _clase(String hora, int asistentes, {int? inscritos}) =>
    AdminClaseHoy(
      hora: hora,
      inscritos: inscritos ?? asistentes,
      asistentes: asistentes,
      cupo: 30,
    );

AdminHomeData _conDatos({
  int pagosPendientes = 0,
  int alumnosPorAprobar = 0,
  int membresiasPorVencer = 0,
  int asistenciasPorAprobar = 0,
  int? inscritosDe20,
}) => AdminHomeData(
  asistenciasHoy: 74,
  capacidadHoy: 180,
  clasesCompletadas: 5,
  clasesTotales: 6,
  nuevosAlumnos: 2,
  ingresos: 120000,
  pagosPendientes: pagosPendientes,
  alumnosPorAprobar: alumnosPorAprobar,
  membresiasPorVencer: membresiasPorVencer,
  asistenciasPorAprobar: asistenciasPorAprobar,
  clases: [
    _clase('07:00', 12),
    _clase('08:00', 9),
    _clase('09:30', 14),
    _clase('15:00', 11),
    _clase('18:30', 16),
    _clase('20:00', 18, inscritos: inscritosDe20),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  double textScale = 1,
}) async {
  // iPhone estrecho: 375 x 812 puntos lógicos.
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(375 * 3, 812 * 3);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(375, 812),
          devicePixelRatio: 3,
          textScaler: TextScaler.linear(textScale),
        ),
        child: screen,
      ),
    ),
  );
  await tester.pump();
}

AdminHomeScreen _screen({
  bool loading = false,
  String? errorMsg,
  AdminHomeData? data,
  VoidCallback? onOpenQr,
  ValueChanged<AdminHomeDestino>? onNavigate,
}) => AdminHomeScreen(
  loading: loading,
  errorMsg: errorMsg,
  data: data ?? _conDatos(),
  now: _ahora,
  onRefresh: () async {},
  onOpenQr: onOpenQr,
  campana: const DashRoundButton(
    icon: Icons.notifications_none_rounded,
    tooltip: 'Notificaciones',
    badge: 7,
  ),
  onNavigate: onNavigate,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Sin esto los tests usan la fuente "Ahem" (cada letra mide 1 em), mucho más
  // ancha que Barlow Condensed, y darían desbordes que no existen en la app.
  setUpAll(() async {
    final loader = FontLoader('BarlowCondensed');
    for (final peso in ['Bold', 'ExtraBold']) {
      loader.addFont(rootBundle.load('assets/fonts/BarlowCondensed-$peso.ttf'));
    }
    await loader.load();
  });

  testWidgets('encabezado: fecha, título y contador de la campana', (
    tester,
  ) async {
    await _pump(
      tester,
      _screen(data: _conDatos(pagosPendientes: 2, alumnosPorAprobar: 1)),
    );

    expect(find.text('lunes 21 de diciembre'), findsOneWidget);
    expect(find.text('PANEL ADMIN'), findsOneWidget);
    expect(find.byTooltip('Códigos QR'), findsOneWidget);
    expect(find.byTooltip('Notificaciones'), findsOneWidget);
    // La campana cuenta notificaciones, no alertas: estas van en su sección.
    expect(find.text('7'), findsOneWidget);
    expect(find.text('2'), findsNWidgets(2)); // alertas + nuevos alumnos
  });

  testWidgets('héroe con datos: cifras, ocupación y fila de vidrio', (
    tester,
  ) async {
    await _pump(tester, _screen());

    expect(find.text('HOY · EN VIVO'), findsOneWidget);
    expect(find.textContaining('74'), findsWidgets);
    expect(find.text('asistencias hoy'), findsOneWidget);
    expect(find.text('41%'), findsOneWidget);
    expect(find.text('OCUPACIÓN'), findsOneWidget);
    expect(find.text('5/6'), findsOneWidget);
    expect(find.text('clases'), findsOneWidget);
    expect(find.text('nuevos alumnos'), findsOneWidget);
    expect(find.text('\$120K'), findsOneWidget);
    expect(find.text('ingresos del mes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ingresos en cero se muestran como \$0', (tester) async {
    await _pump(tester, _screen(data: const AdminHomeData()));
    expect(find.text('\$0'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin alertas muestra "Todo en orden"', (tester) async {
    await _pump(tester, _screen());

    expect(find.text('ALERTAS IMPORTANTES'), findsOneWidget);
    expect(find.text('Todo en orden'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
  });

  testWidgets('con alertas lista las tarjetas y sus botones', (tester) async {
    await _pump(
      tester,
      _screen(
        data: _conDatos(
          pagosPendientes: 2,
          alumnosPorAprobar: 1,
          membresiasPorVencer: 3,
          asistenciasPorAprobar: 3,
          inscritosDe20: 28,
        ),
      ),
    );

    expect(find.text('Todo en orden'), findsNothing);
    expect(find.text('3 asistencias por aprobar'), findsOneWidget);
    expect(find.text('2 pagos pendientes de aprobación'), findsOneWidget);
    expect(find.text('1 alumno nuevo por aprobar'), findsOneWidget);
    expect(find.text('3 membresías vencen en 3 días'), findsOneWidget);
    expect(find.text('Clase de 20:00 casi llena'), findsOneWidget);
    expect(find.text('28 de 30 cupos ocupados'), findsOneWidget);
    expect(find.text('REVISAR'), findsNWidgets(3));
    expect(find.text('VER'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar una alerta navega a su destino', (tester) async {
    final destinos = <AdminHomeDestino>[];
    await _pump(
      tester,
      _screen(
        data: _conDatos(pagosPendientes: 2, inscritosDe20: 28),
        onNavigate: destinos.add,
      ),
    );

    await tester.tap(find.text('2 pagos pendientes de aprobación'));
    await tester.tap(find.text('Clase de 20:00 casi llena'));
    await tester.tap(find.text('Ver todas'));
    expect(destinos, [
      AdminHomeDestino.pagos,
      AdminHomeDestino.clases,
      AdminHomeDestino.clases,
    ]);
  });

  testWidgets('tocar sin onNavigate no falla', (tester) async {
    await _pump(tester, _screen(data: _conDatos(pagosPendientes: 1)));
    await tester.tap(find.text('1 pago pendiente de aprobación'));
    await tester.tap(find.text('Ver todas'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('el botón QR llama a onOpenQr', (tester) async {
    var abierto = 0;
    await _pump(tester, _screen(onOpenQr: () => abierto++));

    await tester.tap(find.byTooltip('Códigos QR'));
    expect(abierto, 1);
  });

  testWidgets('carrusel: estados por hora y clase en curso', (tester) async {
    await _pump(tester, _screen());

    expect(find.text('CLASES DE HOY'), findsOneWidget);
    // 20:03: la de 20:00 está en curso; el resto ya terminó. El carrusel
    // arranca en la clase en curso, así que su tarjeta es visible.
    expect(find.text('20:00'), findsOneWidget);
    expect(find.text('EN CURSO'), findsOneWidget);
    expect(find.text('18/30'), findsOneWidget);
    expect(find.text('LISTA'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('carrusel: las clases de la mañana usan "LISTA" y asistentes', (
    tester,
  ) async {
    final data = AdminHomeData(
      clases: [_clase('07:00', 12), _clase('08:00', 9), _clase('23:00', 0)],
    );
    await _pump(tester, _screen(data: data));

    expect(find.text('07:00'), findsOneWidget);
    expect(find.text('12/30'), findsOneWidget);
    expect(find.text('9/30'), findsOneWidget);
    expect(find.text('LISTA'), findsNWidgets(2));
    expect(find.text('PRÓXIMA'), findsOneWidget);
  });

  testWidgets('carrusel vacío muestra un mensaje', (tester) async {
    await _pump(tester, _screen(data: const AdminHomeData()));
    expect(find.text('Aún no hay clases con reservas hoy'), findsOneWidget);
  });

  testWidgets('estado de carga', (tester) async {
    await _pump(tester, _screen(loading: true));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('HOY · EN VIVO'), findsNothing);
    // El encabezado sigue visible.
    expect(find.text('PANEL ADMIN'), findsOneWidget);
  });

  testWidgets('estado de error', (tester) async {
    await _pump(tester, _screen(errorMsg: 'sin permisos'));

    expect(find.text('NO SE PUDO CARGAR EL PANEL'), findsOneWidget);
    expect(find.text('sin permisos'), findsOneWidget);
    expect(find.text('HOY · EN VIVO'), findsNothing);
  });

  testWidgets('la carga tiene prioridad sobre el error', (tester) async {
    await _pump(tester, _screen(loading: true, errorMsg: 'sin permisos'));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('sin permisos'), findsNothing);
  });

  testWidgets('no desborda con cifras grandes en 375 pt', (tester) async {
    final data = AdminHomeData(
      asistenciasHoy: 1234,
      capacidadHoy: 1500,
      clasesCompletadas: 12,
      clasesTotales: 12,
      nuevosAlumnos: 128,
      ingresos: 12500000,
      pagosPendientes: 12,
      alumnosPorAprobar: 34,
      membresiasPorVencer: 56,
      clases: [for (var i = 6; i < 20; i++) _clase('$i:00', i)],
    );
    await _pump(tester, _screen(data: data));

    expect(find.text('\$12,5M'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no desborda con texto grande del sistema', (tester) async {
    await _pump(
      tester,
      _screen(
        data: _conDatos(
          pagosPendientes: 2,
          alumnosPorAprobar: 1,
          membresiasPorVencer: 3,
          inscritosDe20: 28,
        ),
      ),
      textScale: 1.5,
    );
    expect(tester.takeException(), isNull);
  });
}
