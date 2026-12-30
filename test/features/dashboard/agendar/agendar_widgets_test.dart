import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/agendar_class_tile.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/agendar_logic.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/agendar_month_sheet.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/agendar_widgets.dart';

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(backgroundColor: DashColors.bg, body: child),
);

/// Teléfono angosto (iPhone SE, 375 pt). Con la fuente Ahem de los tests el
/// texto ocupa mucho más que en un dispositivo, así que si no hay overflow
/// aquí tampoco lo habrá allí.
void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _tile({
  CuposInfo? cupos,
  AgendarAccion accion = AgendarAccion.reservar,
  String hora = '07:00',
  String duracion = '60 MIN',
  String instructor = 'Francisco Poveda',
  VoidCallback? onBook,
}) => AgendarClassTile(
  hora: hora,
  duracion: duracion,
  nombre: 'Muay Thai',
  instructor: instructor,
  cupos: cupos ?? cuposInfo(capacidad: 30, inscritos: 0),
  accion: accion,
  onBook: onBook,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_ES', null);
  });

  group('AgendarClassTile', () {
    testWidgets('muestra hora, duración, nombre, instructor y cupos', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(_app(_tile()));

      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('60 MIN'), findsOneWidget);
      expect(find.text('MUAY THAI'), findsOneWidget);
      expect(find.text('Francisco Poveda'), findsOneWidget);
      expect(find.text('FP'), findsOneWidget);
      expect(find.text('30 cupos'), findsOneWidget);
      expect(find.text('RESERVAR'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RESERVAR dispara onBook', (tester) async {
      _telefono(tester);
      var reservas = 0;
      await tester.pumpWidget(_app(_tile(onBook: () => reservas++)));

      await tester.tap(find.text('RESERVAR'));
      expect(reservas, 1);
    });

    testWidgets('quedan pocos cupos: aviso con el número', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(_tile(cupos: cuposInfo(capacidad: 30, inscritos: 27))),
      );

      expect(find.text('¡Últimos 3 cupos!'), findsOneWidget);
      expect(find.text('RESERVAR'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('agendada: botón AGENDADA deshabilitado', (tester) async {
      _telefono(tester);
      var reservas = 0;
      await tester.pumpWidget(
        _app(
          _tile(
            accion: AgendarAccion.agendada,
            hora: '19:30',
            duracion: '90 MIN',
            onBook: () => reservas++,
          ),
        ),
      );

      expect(find.text('AGENDADA'), findsOneWidget);
      expect(find.text('RESERVAR'), findsNothing);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('AGENDADA'));
      expect(reservas, 0);
    });

    testWidgets('llena: texto Llena y botón LLENA sin acción', (tester) async {
      _telefono(tester);
      var reservas = 0;
      await tester.pumpWidget(
        _app(
          _tile(
            cupos: cuposInfo(capacidad: 30, inscritos: 30),
            accion: AgendarAccion.llena,
            onBook: () => reservas++,
          ),
        ),
      );

      expect(find.text('Llena'), findsOneWidget);
      expect(find.text('LLENA'), findsOneWidget);
      await tester.tap(find.text('LLENA'));
      expect(reservas, 0);
    });

    testWidgets('finalizada y suspendida no se pueden reservar', (
      tester,
    ) async {
      _telefono(tester);
      var reservas = 0;
      for (final (accion, etiqueta) in [
        (AgendarAccion.finalizada, 'FINALIZADA'),
        (AgendarAccion.suspendida, 'SUSPENDIDA'),
      ]) {
        await tester.pumpWidget(
          _app(_tile(accion: accion, onBook: () => reservas++)),
        );
        expect(find.text(etiqueta), findsOneWidget);
        await tester.tap(find.text(etiqueta));
        expect(tester.takeException(), isNull);
      }
      expect(reservas, 0);
    });

    testWidgets('mientras cargan los cupos: spinner y sin etiqueta', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          AgendarClassTile(
            hora: '07:00',
            duracion: '60 MIN',
            nombre: 'Muay Thai',
            instructor: 'Francisco Poveda',
            cupos: null,
            accion: AgendarAccion.cargando,
            onBook: () {},
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('RESERVAR'), findsNothing);
      expect(find.textContaining('cupos'), findsNothing);
    });

    testWidgets('bloqueada: atenuada, botón NO DISPONIBLE y el motivo', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          AgendarClassTile(
            hora: '15:00',
            duracion: '90 MIN',
            nombre: 'Muay Ying',
            instructor: 'Dante',
            cupos: cuposInfo(capacidad: 20, inscritos: 3),
            accion: AgendarAccion.bloqueada,
            motivoBloqueo: 'Solo para peleadoras',
            onBook: () {},
          ),
        ),
      );

      expect(find.text('NO DISPONIBLE'), findsOneWidget);
      expect(find.text('Solo para peleadoras'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0.5);
      expect(tester.takeException(), isNull);
    });

    for (final ancho in [320.0, 375.0, 430.0]) {
      testWidgets('sin overflow en todos los estados a $ancho pt', (
        tester,
      ) async {
        _telefono(tester, ancho: ancho);
        for (final accion in AgendarAccion.values) {
          for (final inscritos in [0, 27, 30]) {
            await tester.pumpWidget(
              _app(
                _tile(
                  accion: accion,
                  cupos: cuposInfo(capacidad: 30, inscritos: inscritos),
                  instructor: 'Francisco Alejandro Poveda Santibáñez',
                  hora: '19:30',
                  duracion: '90 MIN',
                ),
              ),
            );
            expect(tester.takeException(), isNull);
          }
        }
      });
    }
  });

  group('AgendarPlanChip', () {
    testWidgets('plan ilimitado', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(const AgendarPlanChip(clasesPorMes: null, usadas: 3)),
      );
      expect(find.text('Plan ilimitado'), findsOneWidget);
      expect(find.byIcon(Icons.all_inclusive_rounded), findsOneWidget);
    });

    testWidgets('plan limitado: X de Y clases con mini barra', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(const AgendarPlanChip(clasesPorMes: 8, usadas: 5)),
      );
      expect(find.text('5 de 8 clases'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Plan ilimitado'), findsNothing);
    });
  });

  group('AgendarDateBar', () {
    testWidgets('fecha larga en mayúsculas y chip a la derecha', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          AgendarDateBar(
            fecha: dashFechaLarga(DateTime(2026, 12, 22)),
            trailing: const AgendarPlanChip(clasesPorMes: null, usadas: 0),
          ),
        ),
      );
      expect(find.text('MARTES 22 DE DICIEMBRE'), findsOneWidget);
      expect(find.text('Plan ilimitado'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('una fecha muy larga no desborda', (tester) async {
      _telefono(tester, ancho: 320);
      await tester.pumpWidget(
        _app(
          AgendarDateBar(
            fecha: dashFechaLarga(DateTime(2026, 9, 30)),
            trailing: const AgendarPlanChip(clasesPorMes: 8, usadas: 5),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('AgendarMonthButton y estados', () {
    testWidgets('botón del mes responde al toque', (tester) async {
      _telefono(tester);
      var toques = 0;
      await tester.pumpWidget(
        _app(AgendarMonthButton(label: 'DIC 2026', onTap: () => toques++)),
      );
      expect(find.text('DIC 2026'), findsOneWidget);
      await tester.tap(find.text('DIC 2026'));
      expect(toques, 1);
    });

    testWidgets('encabezado angosto con el botón no desborda', (tester) async {
      _telefono(tester, ancho: 320);
      await tester.pumpWidget(
        _app(
          AgendarHeader(
            title: 'Agendar clase',
            action: AgendarMonthButton(label: 'DIC 2026', onTap: () {}),
          ),
        ),
      );
      expect(find.text('AGENDAR CLASE'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('etiqueta de franja', (tester) async {
      await tester.pumpWidget(_app(const AgendarGrupoLabel('Mañana')));
      expect(find.text('MAÑANA'), findsOneWidget);
    });

    testWidgets('estado vacío conserva el mensaje', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(_app(const AgendarEmptyState()));
      expect(
        find.text('No hay clases disponibles\npara este día'),
        findsOneWidget,
      );
    });

    testWidgets('estado de error: mensaje y pista de índice', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(const AgendarErrorState(mensaje: 'The query requires an index')),
      );
      expect(find.text('Error al cargar clases'), findsOneWidget);
      expect(find.text('The query requires an index'), findsOneWidget);
      expect(find.textContaining('Necesitas crear un índice'), findsOneWidget);
    });

    testWidgets('estado de error sin índice no muestra la pista', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(const AgendarErrorState(mensaje: 'Permiso denegado')),
      );
      expect(find.textContaining('Necesitas crear un índice'), findsNothing);
    });
  });

  group('AgendarWeekStrip', () {
    // Ancho de 480: la tira compartida esta pensada para fuentes condensadas
    // y con Ahem no cabe en 375. Aqui solo se prueban toques y deslizamientos.
    List<DashDay> dias() => diasDeSemana(
      seleccionado: DateTime(2026, 12, 22),
      hoy: DateTime(2026, 12, 21),
      ultimoDia: DateTime(2027, 3, 21),
      horarios: null,
    );

    testWidgets('tocar un día lo selecciona', (tester) async {
      _telefono(tester, ancho: 480);
      DateTime? elegido;
      await tester.pumpWidget(
        _app(AgendarWeekStrip(days: dias(), onSelect: (d) => elegido = d)),
      );
      expect(find.text('HOY'), findsOneWidget);

      await tester.tap(find.text('24'));
      expect(elegido, DateTime(2026, 12, 24));
    });

    testWidgets('deslizar a la izquierda va a la semana siguiente', (
      tester,
    ) async {
      _telefono(tester, ancho: 480);
      var siguiente = 0;
      var anterior = 0;
      await tester.pumpWidget(
        _app(
          AgendarWeekStrip(
            days: dias(),
            onSelect: (_) {},
            onNextWeek: () => siguiente++,
            onPrevWeek: () => anterior++,
          ),
        ),
      );

      await tester.fling(find.byType(DashDayStrip), const Offset(-250, 0), 900);
      expect((siguiente, anterior), (1, 0));
    });

    testWidgets('deslizar a la derecha va a la semana anterior', (
      tester,
    ) async {
      _telefono(tester, ancho: 480);
      var siguiente = 0;
      var anterior = 0;
      await tester.pumpWidget(
        _app(
          AgendarWeekStrip(
            days: dias(),
            onSelect: (_) {},
            onNextWeek: () => siguiente++,
            onPrevWeek: () => anterior++,
          ),
        ),
      );

      await tester.fling(find.byType(DashDayStrip), const Offset(250, 0), 900);
      expect((siguiente, anterior), (0, 1));
    });
  });

  group('AgendarMonthPanel', () {
    final hoy = DateTime(2026, 12, 21);
    final ultimo = DateTime(2027, 3, 21);

    Widget panel({
      DateTime? seleccionado,
      ValueChanged<DateTime>? onSelect,
      bool Function(DateTime)? hasClasses,
      bool Function(DateTime)? hasBooking,
    }) => _app(
      Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: AgendarMonthPanel(
            selected: seleccionado ?? DateTime(2026, 12, 22),
            today: hoy,
            lastDay: ultimo,
            hasClasses: hasClasses ?? (_) => true,
            hasBooking: hasBooking ?? (_) => false,
            onSelect: onSelect ?? (_) {},
          ),
        ),
      ),
    );

    testWidgets('título del mes, días de la semana y leyenda', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(panel());
      await tester.pumpAndSettle();

      expect(find.text('DICIEMBRE 2026'), findsOneWidget);
      for (final d in dashWeekdayShort) {
        expect(find.text(d), findsOneWidget);
      }
      expect(find.text('Hay clases'), findsOneWidget);
      expect(find.text('Tienes clase'), findsOneWidget);
      expect(find.text('IR A HOY'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('elegir un día devuelve esa fecha', (tester) async {
      _telefono(tester);
      DateTime? elegido;
      await tester.pumpWidget(panel(onSelect: (d) => elegido = d));
      await tester.pumpAndSettle();

      await tester.tap(find.text('23'));
      expect(elegido, DateTime(2026, 12, 23));
    });

    testWidgets('un día anterior a hoy no es elegible', (tester) async {
      _telefono(tester);
      DateTime? elegido;
      await tester.pumpWidget(panel(onSelect: (d) => elegido = d));
      await tester.pumpAndSettle();

      await tester.tap(find.text('15'));
      expect(elegido, isNull);
    });

    testWidgets('IR A HOY devuelve hoy', (tester) async {
      _telefono(tester);
      DateTime? elegido;
      await tester.pumpWidget(
        panel(
          seleccionado: DateTime(2027, 1, 12),
          onSelect: (d) => elegido = d,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('ENERO 2027'), findsOneWidget);

      await tester.tap(find.text('IR A HOY'));
      expect(elegido, DateTime(2026, 12, 21));
    });

    testWidgets('las flechas cambian de mes dentro del rango agendable', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(panel());
      await tester.pumpAndSettle();

      // En el mes actual no se puede retroceder.
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();
      expect(find.text('DICIEMBRE 2026'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      expect(find.text('ENERO 2027'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();
      expect(find.text('DICIEMBRE 2026'), findsOneWidget);

      // Último mes agendable: marzo 2027. No hay más allá.
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byIcon(Icons.chevron_right_rounded));
        await tester.pumpAndSettle();
      }
      expect(find.text('MARZO 2027'), findsOneWidget);
    });

    testWidgets('consulta los puntos de clases y de reservas', (tester) async {
      _telefono(tester);
      final consultadosClases = <int>{};
      final consultadosReserva = <int>{};
      await tester.pumpWidget(
        panel(
          hasClasses: (d) {
            if (d.month == 12) consultadosClases.add(d.day);
            return d.day.isEven;
          },
          hasBooking: (d) {
            if (d.month == 12) consultadosReserva.add(d.day);
            return d.day == 22;
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(consultadosClases, containsAll([1, 15, 22, 31]));
      expect(consultadosReserva, containsAll([1, 22, 31]));
    });

    testWidgets('sin overflow en pantalla angosta', (tester) async {
      _telefono(tester, ancho: 320, alto: 568);
      await tester.pumpWidget(panel());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('etiquetaDeAccion', () {
    test('al reservar para un hijo dice a quién', () {
      expect(
        etiquetaDeAccion(AgendarAccion.reservar, nombreHijo: 'Mateo'),
        'RESERVAR A MATEO',
      );
    });

    test('sin hijo o en otra acción, la etiqueta normal', () {
      expect(etiquetaDeAccion(AgendarAccion.reservar), 'RESERVAR');
      expect(
        etiquetaDeAccion(AgendarAccion.agendada, nombreHijo: 'Mateo'),
        AgendarAccion.agendada.etiqueta,
      );
    });
  });
}
