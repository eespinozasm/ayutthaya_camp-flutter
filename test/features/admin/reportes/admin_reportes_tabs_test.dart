import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_reportes_common.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_reportes_daily_tab.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_reportes_monthly_tab.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_reportes_weekly_tab.dart';

/// Lunes 21-dic-2026 20:03 (la fecha de los mockups).
final _hoy = DateTime(2026, 12, 21, 20, 3);

Future<void> _telefono375(WidgetTester tester) async {
  tester.view.physicalSize = const Size(375 * 3, 812 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(backgroundColor: DashColors.bg, body: child),
);

/// Bombea lo suficiente para que el stream entregue y se reconstruya.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void _sinErrores(WidgetTester tester) {
  final error = tester.takeException();
  if (error is FlutterError) fail(error.toStringDeep());
  expect(error, isNull);
}

Map<String, dynamic> _dailyData() => {
  'totalAsistencias': 74,
  'clasesCompletadas': 5,
  'clasesTotales': 6,
  'alumnosNuevos': 2,
  'pagosRecibidos': 120000,
  'tasaAsistencia': 41,
  'clases': [
    {
      'hora': '07:00',
      'inscritos': 12,
      'asistieron': 9,
      'faltas': 1,
      'porAprobar': 2,
      'capacidad': 30,
      'finalizada': true,
    },
    {
      'hora': '18:30',
      'inscritos': 16,
      'asistieron': 0,
      'faltas': 0,
      'porAprobar': 0,
      'capacidad': 30,
      'finalizada': false,
    },
  ],
};

Map<String, dynamic> _dailyVacio() => {
  'totalAsistencias': 0,
  'clasesCompletadas': 0,
  'clasesTotales': 0,
  'alumnosNuevos': 0,
  'pagosRecibidos': 0,
  'tasaAsistencia': 0,
  'clases': [],
};

Map<String, dynamic> _weeklyData({String tendencia = 'up', int comp = 8}) => {
  'totalAsistencias': 358,
  'promedioAsistenciaDiaria': 51,
  'alumnosActivos': 66,
  'alumnosNuevos': 3,
  'ingresosSemana': 850000,
  'comparacionSemanaAnterior': comp,
  'asistenciaPorDia': [
    for (final v in [58, 71, 64, 80, 52, 33, 0])
      {'dia': 'x', 'fecha': '1', 'asistencias': v, 'capacidad': 90},
  ],
  'claseMasPopular': {'hora': '18:30', 'asistencias': 84},
  'claseMenosPopular': {'hora': '15:00', 'asistencias': 31},
  'tendencia': tendencia,
};

Map<String, dynamic> _weeklyVacio() => {
  'totalAsistencias': 0,
  'promedioAsistenciaDiaria': 0,
  'alumnosActivos': 0,
  'alumnosNuevos': 0,
  'ingresosSemana': 0,
  'comparacionSemanaAnterior': 0,
  'asistenciaPorDia': [],
  'claseMasPopular': {'hora': 'N/A', 'asistencias': 0},
  'claseMenosPopular': {'hora': 'N/A', 'asistencias': 0},
  'tendencia': 'stable',
};

Map<String, dynamic> _monthlyData() => {
  'totalAsistencias': 1640,
  'promedioAsistenciaDiaria': 55,
  'alumnosActivos': 66,
  'alumnosNuevos': 8,
  'alumnosInactivos': 4,
  'ingresosMensualidad': 2900000,
  'ingresosMatricula': 300000,
  'ingresosTotal': 3200000,
  'tasaRetencion': 94,
  'clasesOcupacionPromedio': [
    {'hora': '07:00', 'ocupacion': 72},
    {'hora': '18:30', 'ocupacion': 84},
  ],
  'diasConMasAsistencia': [
    {'dia': 'Martes', 'asistencias': 412},
    {'dia': 'Jueves', 'asistencias': 388},
    {'dia': 'Lunes', 'asistencias': 351},
  ],
};

/// Exactamente lo que devuelve el VM en un mes sin pagos aprobados (o cuando
/// su `catch` devuelve el mapa de ceros): el caso que rompía la pestaña.
Map<String, dynamic> _monthlyVacio() => {
  'totalAsistencias': 0,
  'promedioAsistenciaDiaria': 0,
  'alumnosActivos': 0,
  'alumnosNuevos': 0,
  'alumnosInactivos': 0,
  'ingresosMensualidad': 0,
  'ingresosMatricula': 0,
  'ingresosTotal': 0,
  'tasaRetencion': 0,
  'clasesOcupacionPromedio': [],
  'diasConMasAsistencia': [],
};

AdminReportStreamFactory _always(
  Map<String, dynamic> data, [
  List<DateTime>? log,
]) {
  return (date) {
    log?.add(date);
    return Stream.value(data);
  };
}

void main() {
  group('Pestaña Diario', () {
    testWidgets('muestra KPIs, selector y barras por clase (375 pt)', (
      tester,
    ) async {
      await _telefono375(tester);
      await tester.pumpWidget(
        _host(
          AdminReportesDailyTab(
            reportFor: _always(_dailyData()),
            now: () => _hoy,
          ),
        ),
      );
      await _settle(tester);

      expect(find.text('LUNES 21 DIC'), findsOneWidget);
      expect(find.text('2026 · hoy'), findsOneWidget);
      expect(find.text('IR A HOY'), findsNothing);

      expect(find.text('ASISTENCIAS'), findsOneWidget);
      expect(find.textContaining('74'), findsOneWidget);
      expect(find.text('41% de ocupación'), findsOneWidget);
      expect(find.text('CLASES'), findsOneWidget);
      expect(find.textContaining('/6'), findsOneWidget);
      expect(find.text('NUEVOS ALUMNOS'), findsOneWidget);
      expect(find.text('+2'), findsOneWidget); // chip de variación
      expect(find.text('INGRESOS'), findsOneWidget);
      expect(find.textContaining(r'$120K'), findsOneWidget);

      expect(find.text('ASISTENCIA POR CLASE'), findsOneWidget);
      expect(find.text('cupo 30'), findsOneWidget);
      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('12 · 40%'), findsOneWidget);
      expect(find.text('18:30'), findsOneWidget);
      expect(find.text('16 · 53%'), findsOneWidget);
      expect(find.textContaining('9 asistieron'), findsOneWidget);
      expect(find.textContaining('2 por aprobar'), findsOneWidget);
      expect(find.textContaining('1 falta'), findsOneWidget);
      _sinErrores(tester);
    });

    testWidgets('sin datos: estado vacío amable y KPIs en cero', (
      tester,
    ) async {
      await _telefono375(tester);
      await tester.pumpWidget(
        _host(
          AdminReportesDailyTab(
            reportFor: _always(_dailyVacio()),
            now: () => _hoy,
          ),
        ),
      );
      await _settle(tester);

      expect(find.text('Sin clases con reservas'), findsOneWidget);
      expect(find.textContaining(r'$0'), findsOneWidget);
      expect(find.text('cupo 30'), findsNothing);
      _sinErrores(tester);
    });

    testWidgets('tolera tipos y valores límite sin lanzar', (tester) async {
      await _telefono375(tester);
      final raro = {
        'totalAsistencias': 3.0,
        'clasesCompletadas': 1.0,
        'clasesTotales': null,
        'alumnosNuevos': double.nan,
        'pagosRecibidos': 99999999.0,
        'tasaAsistencia': double.infinity,
        'clases': [
          {
            'hora': '07:00',
            'inscritos': 12.0,
            'capacidad': 0, // 0 cupos: no divide por cero
            'asistieron': 99999,
            'faltas': 99999,
            'porAprobar': 99999,
          },
          {'hora': null, 'inscritos': -4, 'capacidad': 30},
          'no-es-un-mapa',
        ],
      };
      await tester.pumpWidget(
        _host(AdminReportesDailyTab(reportFor: _always(raro), now: () => _hoy)),
      );
      await _settle(tester);

      expect(find.text('12 · 0%'), findsOneWidget);
      expect(find.text('--:--'), findsOneWidget);
      _sinErrores(tester);
    });

    testWidgets('anterior / siguiente / ir a hoy con las mismas acciones', (
      tester,
    ) async {
      await _telefono375(tester);
      final pedidas = <DateTime>[];
      await tester.pumpWidget(
        _host(
          AdminReportesDailyTab(
            reportFor: _always(_dailyData(), pedidas),
            now: () => _hoy,
          ),
        ),
      );
      await _settle(tester);
      expect(pedidas, [DateTime(2026, 12, 21)]);

      await tester.tap(find.byTooltip('Día anterior'));
      await _settle(tester);
      expect(find.text('DOMINGO 20 DIC'), findsOneWidget);
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('IR A HOY'), findsOneWidget);

      await tester.tap(find.byTooltip('Día siguiente'));
      await tester.tap(find.byTooltip('Día siguiente'));
      await _settle(tester);
      expect(find.text('MARTES 22 DIC'), findsOneWidget);

      await tester.tap(find.text('IR A HOY'));
      await _settle(tester);
      expect(find.text('LUNES 21 DIC'), findsOneWidget);
      expect(find.text('IR A HOY'), findsNothing);
      expect(pedidas.last, DateTime(2026, 12, 21));
      expect(pedidas.length, 5);
      _sinErrores(tester);
    });

    testWidgets('carga: spinner mientras no llega el primer dato', (
      tester,
    ) async {
      final controller = StreamController<Map<String, dynamic>>();
      addTearDown(controller.close);
      await tester.pumpWidget(
        _host(
          AdminReportesDailyTab(
            reportFor: (_) => controller.stream,
            now: () => _hoy,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // El selector sigue usable mientras carga.
      expect(find.text('LUNES 21 DIC'), findsOneWidget);

      controller.add(_dailyVacio());
      await _settle(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('error: mensaje con Reintentar que vuelve a pedir el reporte', (
      tester,
    ) async {
      var llamadas = 0;
      await tester.pumpWidget(
        _host(
          AdminReportesDailyTab(
            now: () => _hoy,
            reportFor: (_) {
              llamadas++;
              return llamadas == 1
                  ? Stream.error(StateError('sin red'))
                  : Stream.value(_dailyData());
            },
          ),
        ),
      );
      await _settle(tester);
      expect(find.text('No pudimos cargar el reporte'), findsOneWidget);
      expect(find.text('REINTENTAR'), findsOneWidget);

      await tester.tap(find.text('REINTENTAR'));
      await _settle(tester);
      expect(llamadas, 2);
      expect(find.text('No pudimos cargar el reporte'), findsNothing);
      expect(find.text('07:00'), findsOneWidget);
      _sinErrores(tester);
    });

    testWidgets('un dato que no se puede interpretar cae al estado de error', (
      tester,
    ) async {
      // Defensa en profundidad: aunque algo fallara al leer el mapa, jamás
      // se llega a un ErrorWidget gris.
      await tester.pumpWidget(
        _host(
          AdminReportesLiveData<int>(
            stream: Stream.value({'x': 1}),
            parse: (_) => throw const FormatException('forma inesperada'),
            builder: (context, data) => Text('$data'),
          ),
        ),
      );
      await _settle(tester);
      expect(find.text('No pudimos cargar el reporte'), findsOneWidget);
      _sinErrores(tester);
    });

    testWidgets('reconstruir el padre no vuelve a crear el stream', (
      tester,
    ) async {
      var creados = 0;
      late StateSetter rebuild;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return AdminReportesDailyTab(
                now: () => _hoy,
                reportFor: (_) {
                  creados++;
                  return Stream.value(_dailyData());
                },
              );
            },
          ),
        ),
      );
      await _settle(tester);
      rebuild(() {});
      await _settle(tester);
      rebuild(() {});
      await _settle(tester);
      expect(creados, 1);
      expect(find.text('07:00'), findsOneWidget); // sin volver a "cargando"
    });

    testWidgets('active=false pausa la suscripción y active=true la reanuda', (
      tester,
    ) async {
      var pausas = 0;
      var reanudaciones = 0;
      late StateSetter rebuild;
      var active = true;
      final controller = StreamController<Map<String, dynamic>>(
        onPause: () => pausas++,
        onResume: () => reanudaciones++,
      );
      addTearDown(controller.close);

      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return AdminReportesDailyTab(
                now: () => _hoy,
                active: active,
                reportFor: (_) => controller.stream,
              );
            },
          ),
        ),
      );
      controller.add(_dailyData());
      await _settle(tester);

      rebuild(() => active = false);
      await _settle(tester);
      expect(pausas, 1);

      rebuild(() => active = true);
      await _settle(tester);
      expect(reanudaciones, 1);
      expect(find.text('07:00'), findsOneWidget); // conserva el último dato
    });
  });

  group('Pestaña Semanal', () {
    testWidgets('KPIs, gráfico con hoy resaltado y análisis (375 pt)', (
      tester,
    ) async {
      await _telefono375(tester);
      await tester.pumpWidget(
        _host(
          AdminReportesWeeklyTab(
            reportFor: _always(_weeklyData()),
            now: () => _hoy,
          ),
        ),
      );
      await _settle(tester);

      expect(find.text('21 – 27 DIC'), findsOneWidget);
      expect(find.text('Semana 52 · 2026'), findsOneWidget);
      expect(find.text('SEMANA ACTUAL'), findsNothing);

      expect(find.textContaining('358'), findsOneWidget);
      expect(find.text('~51 por día'), findsOneWidget);
      expect(find.text('+3 esta semana'), findsOneWidget);
      expect(find.textContaining(r'$850K'), findsOneWidget);
      // La tendencia es una cifra con chip, no una tarjeta roja.
      expect(find.text('TENDENCIA'), findsOneWidget);
      expect(find.textContaining('+8%'), findsOneWidget);
      expect(find.text('Sube'), findsOneWidget);
      expect(find.text('vs semana anterior'), findsOneWidget);

      expect(find.text('ASISTENCIA DIARIA'), findsOneWidget);
      expect(find.text('hoy en naranja'), findsOneWidget);
      for (final dia in ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM']) {
        expect(find.text(dia), findsOneWidget);
      }
      expect(find.text('21'), findsOneWidget);
      expect(find.text('27'), findsOneWidget);

      // Hoy (lunes) lleva brillo; los demás no.
      BoxDecoration deco(int i) =>
          tester
                  .widget<Container>(find.byKey(ValueKey('adminReportesBar$i')))
                  .decoration!
              as BoxDecoration;
      expect(deco(0).boxShadow, isNotNull);
      for (var i = 1; i < 7; i++) {
        expect(deco(i).boxShadow, isNull);
      }
      // Alturas relativas al máximo de la semana (80 -> 84 px).
      expect(
        tester.getSize(find.byKey(const ValueKey('adminReportesBar3'))).height,
        84,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('adminReportesBar1'))).height,
        closeTo(74.55, 0.01),
      );

      expect(find.text('ANÁLISIS DE HORARIOS'), findsOneWidget);
      expect(find.text('MÁS POPULAR'), findsOneWidget);
      expect(find.text('18:30'), findsOneWidget);
      expect(find.text('OPORTUNIDAD DE MEJORA'), findsOneWidget);
      expect(find.text('15:00'), findsOneWidget);
      _sinErrores(tester);
    });

    testWidgets('semana vacía: barras en cero siempre visibles y "—"', (
      tester,
    ) async {
      await _telefono375(tester);
      await tester.pumpWidget(
        _host(
          AdminReportesWeeklyTab(
            reportFor: _always(_weeklyVacio()),
            now: () => _hoy,
          ),
        ),
      );
      await _settle(tester);

      for (var i = 0; i < 7; i++) {
        final bar = find.byKey(ValueKey('adminReportesBar$i'));
        expect(bar, findsOneWidget);
        expect(tester.getSize(bar).height, 4); // tope gris
      }
      expect(find.text('—'), findsNWidgets(2));
      expect(find.text('N/A'), findsNothing);
      expect(find.text('Igual'), findsOneWidget);
      expect(find.textContaining('0%'), findsWidgets);
      _sinErrores(tester);
    });

    testWidgets('tendencia a la baja: cifra negativa y chip Baja', (
      tester,
    ) async {
      await _telefono375(tester);
      await tester.pumpWidget(
        _host(
          AdminReportesWeeklyTab(
            reportFor: _always(_weeklyData(tendencia: 'down', comp: -100)),
            now: () => _hoy,
          ),
        ),
      );
      await _settle(tester);
      expect(find.textContaining('-100%'), findsOneWidget);
      expect(find.text('Baja'), findsOneWidget);
      _sinErrores(tester);
    });

    testWidgets(
      'navega por semanas y vuelve a la actual (lunes a medianoche)',
      (tester) async {
        await _telefono375(tester);
        final pedidas = <DateTime>[];
        await tester.pumpWidget(
          _host(
            AdminReportesWeeklyTab(
              reportFor: _always(_weeklyData(), pedidas),
              now: () => _hoy,
            ),
          ),
        );
        await _settle(tester);
        expect(pedidas.single, DateTime(2026, 12, 21)); // sin hora

        await tester.tap(find.byTooltip('Semana anterior'));
        await _settle(tester);
        expect(pedidas.last, DateTime(2026, 12, 14));
        expect(find.text('14 – 20 DIC'), findsOneWidget);
        expect(find.text('SEMANA ACTUAL'), findsOneWidget);
        // Otra semana: nadie es "hoy".
        expect(find.text('hoy en naranja'), findsNothing);
        for (var i = 0; i < 7; i++) {
          final deco =
              tester
                      .widget<Container>(
                        find.byKey(ValueKey('adminReportesBar$i')),
                      )
                      .decoration!
                  as BoxDecoration;
          expect(deco.boxShadow, isNull);
        }

        await tester.tap(find.byTooltip('Semana siguiente'));
        await tester.tap(find.byTooltip('Semana siguiente'));
        await _settle(tester);
        expect(find.text('28 DIC – 3 ENE'), findsOneWidget);

        await tester.tap(find.text('SEMANA ACTUAL'));
        await _settle(tester);
        expect(pedidas.last, DateTime(2026, 12, 21));
        expect(find.text('21 – 27 DIC'), findsOneWidget);
        _sinErrores(tester);
      },
    );

    testWidgets('hoy se marca por fecha completa, no por número de día', (
      tester,
    ) async {
      await _telefono375(tester);
      // Hoy es 21-dic; se navega 4 semanas adelante.
      await tester.pumpWidget(
        _host(
          AdminReportesWeeklyTab(
            reportFor: _always(_weeklyData()),
            now: () => DateTime(2026, 12, 21),
          ),
        ),
      );
      await _settle(tester);
      await tester.tap(find.byTooltip('Semana siguiente'));
      await tester.tap(find.byTooltip('Semana siguiente'));
      await tester.tap(find.byTooltip('Semana siguiente'));
      await tester.tap(find.byTooltip('Semana siguiente'));
      await _settle(tester);
      // Semana del 18-ene-2027: el jueves es 21-ene (mismo número de día que
      // "hoy", 21-dic) pero no es hoy, así que no se resalta nada.
      for (var i = 0; i < 7; i++) {
        final deco =
            tester
                    .widget<Container>(
                      find.byKey(ValueKey('adminReportesBar$i')),
                    )
                    .decoration!
                as BoxDecoration;
        expect(deco.boxShadow, isNull);
      }
      _sinErrores(tester);
    });
  });

  group('Pestaña Mensual', () {
    testWidgets('KPIs, desglose, ocupación y podio (375 pt)', (tester) async {
      await _telefono375(tester);
      await tester.pumpWidget(
        _host(
          AdminReportesMonthlyTab(
            reportFor: _always(_monthlyData()),
            now: () => _hoy,
          ),
        ),
      );
      await _settle(tester);

      expect(find.text('DICIEMBRE'), findsOneWidget);
      expect(find.text('2026 · mes en curso'), findsOneWidget);
      expect(find.text('MES ACTUAL'), findsNothing);

      expect(find.textContaining('1.640'), findsOneWidget);
      expect(find.text('~55 por día'), findsOneWidget);
      expect(find.text('+8 nuevos'), findsOneWidget);
      expect(find.textContaining(r'$3,2M'), findsOneWidget);
      expect(find.textContaining('94%'), findsOneWidget);
      expect(find.text('4 bajas'), findsOneWidget);

      expect(find.text('DESGLOSE DE INGRESOS'), findsOneWidget);
      expect(find.text(r'$3.200.000'), findsOneWidget);
      expect(find.textContaining(r'$2,9M'), findsOneWidget);
      expect(find.textContaining(r'$300K'), findsOneWidget);
      expect(find.text('Sin pagos aprobados en este período.'), findsNothing);
      // La barra apilada se ve: ambos tramos con alto y proporción 2,9M : 0,3M.
      final mens = tester.getSize(
        find.byKey(const ValueKey('adminReportesStackMensualidad')),
      );
      final matr = tester.getSize(
        find.byKey(const ValueKey('adminReportesStackMatricula')),
      );
      expect(mens.height, 14);
      expect(matr.height, 14);
      expect(mens.width / matr.width, closeTo(2900 / 300, 0.3));

      expect(find.text('OCUPACIÓN POR HORARIO'), findsOneWidget);
      expect(find.text('72%'), findsOneWidget);
      expect(find.text('84%'), findsOneWidget);

      expect(find.text('DÍAS CON MÁS ASISTENCIA'), findsOneWidget);
      expect(find.text('1.º'), findsOneWidget);
      expect(find.text('MARTES'), findsOneWidget);
      expect(find.text('412 asist.'), findsOneWidget);
      expect(find.text('JUEVES'), findsOneWidget);
      expect(find.text('LUNES'), findsOneWidget);
      _sinErrores(tester);
    });

    testWidgets(
      'REGRESIÓN: mes sin ingresos (total 0) ya no rompe la pestaña',
      (tester) async {
        await _telefono375(tester);
        await tester.pumpWidget(
          _host(
            AdminReportesMonthlyTab(
              reportFor: _always(_monthlyVacio()),
              now: () => _hoy,
            ),
          ),
        );
        await _settle(tester);

        // Antes: `(0 / 0 * 100).toInt()` dentro del builder -> UnsupportedError
        // "Infinity or NaN toInt" -> ErrorWidget gris en release.
        _sinErrores(tester);
        expect(find.text(r'$0'), findsWidgets);
        expect(
          find.text('Sin pagos aprobados en este período.'),
          findsOneWidget,
        );
        expect(find.text('Sin horarios con clases'), findsOneWidget);
        expect(find.text('Sin asistencias registradas'), findsOneWidget);
        expect(find.text('INGRESOS'), findsOneWidget);
        expect(find.text('RETENCIÓN'), findsOneWidget);
      },
    );

    testWidgets('ingresos en double / valores raros tampoco rompen', (
      tester,
    ) async {
      await _telefono375(tester);
      final raro = _monthlyVacio()
        ..['ingresosTotal'] = 0.0
        ..['ingresosMensualidad'] = 0.0
        ..['ingresosMatricula'] = double.nan
        ..['tasaRetencion'] = 100.0
        ..['clasesOcupacionPromedio'] = [
          {'hora': '07:00', 'ocupacion': 150.0},
          {'hora': '09:30', 'ocupacion': -5},
        ]
        ..['diasConMasAsistencia'] = [
          {'dia': 'Miércoles', 'asistencias': 0},
        ];
      await tester.pumpWidget(
        _host(
          AdminReportesMonthlyTab(reportFor: _always(raro), now: () => _hoy),
        ),
      );
      await _settle(tester);

      expect(
        find.text('100%'),
        findsNWidgets(2),
      ); // retención + ocupación topada
      expect(find.text('0%'), findsOneWidget);
      _sinErrores(tester);
    });

    testWidgets('solo mensualidades: la barra apilada tiene un tramo', (
      tester,
    ) async {
      await _telefono375(tester);
      final data = _monthlyData()
        ..['ingresosMatricula'] = 0
        ..['ingresosMensualidad'] = 50000
        ..['ingresosTotal'] = 50000;
      await tester.pumpWidget(
        _host(
          AdminReportesMonthlyTab(reportFor: _always(data), now: () => _hoy),
        ),
      );
      await _settle(tester);
      expect(find.text(r'$50.000'), findsOneWidget);
      expect(find.textContaining(r'$0'), findsOneWidget); // leyenda matrículas
      _sinErrores(tester);
    });

    testWidgets('navega por meses y vuelve al actual', (tester) async {
      await _telefono375(tester);
      final pedidas = <DateTime>[];
      await tester.pumpWidget(
        _host(
          AdminReportesMonthlyTab(
            reportFor: _always(_monthlyData(), pedidas),
            now: () => _hoy,
          ),
        ),
      );
      await _settle(tester);
      expect(pedidas.single, DateTime(2026, 12, 1));

      await tester.tap(find.byTooltip('Mes siguiente'));
      await _settle(tester);
      expect(pedidas.last, DateTime(2027, 1, 1));
      expect(find.text('ENERO'), findsOneWidget);
      expect(find.text('2027'), findsOneWidget);
      expect(find.text('MES ACTUAL'), findsOneWidget);

      await tester.tap(find.byTooltip('Mes anterior'));
      await tester.tap(find.byTooltip('Mes anterior'));
      await _settle(tester);
      expect(find.text('NOVIEMBRE'), findsOneWidget);

      await tester.tap(find.text('MES ACTUAL'));
      await _settle(tester);
      expect(pedidas.last, DateTime(2026, 12, 1));
      expect(find.text('2026 · mes en curso'), findsOneWidget);
      _sinErrores(tester);
    });
  });

  testWidgets('las tres pestañas caben en 320 pt con datos extremos', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320 * 3, 700 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final grande = _monthlyData()
      ..['totalAsistencias'] = 987654
      ..['ingresosMensualidad'] = 987654321
      ..['ingresosMatricula'] = 123456789
      ..['ingresosTotal'] = 1111111110
      ..['diasConMasAsistencia'] = [
        {'dia': 'Miércoles', 'asistencias': 123456},
        {'dia': 'Miércoles', 'asistencias': 123456},
        {'dia': 'Miércoles', 'asistencias': 123456},
      ];
    for (final tab in <Widget>[
      AdminReportesDailyTab(reportFor: _always(_dailyData()), now: () => _hoy),
      AdminReportesWeeklyTab(
        reportFor: _always(_weeklyData()),
        now: () => _hoy,
      ),
      AdminReportesMonthlyTab(reportFor: _always(grande), now: () => _hoy),
    ]) {
      await tester.pumpWidget(_host(tab));
      await _settle(tester);
      _sinErrores(tester);
    }
  });
}
