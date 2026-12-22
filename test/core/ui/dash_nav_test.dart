import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_nav.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

const _inicio = DashNavEntry(icon: Icons.home_rounded, label: 'Inicio');
const _agendar = DashNavEntry(
  icon: Icons.calendar_month_rounded,
  label: 'Agendar',
);
const _misClases = DashNavEntry(
  icon: Icons.fitness_center,
  label: 'Mis Clases',
);
const _pagos = DashNavEntry(icon: Icons.payments_rounded, label: 'Pagos');

DashNavEntry _escanear([VoidCallback? onTap]) => DashNavEntry(
  icon: Icons.qr_code_scanner_rounded,
  label: 'Escanear',
  onTap: onTap ?? () {},
);

Widget _app({
  required List<DashNavEntry> items,
  int selected = 0,
  ValueChanged<int>? onSelect,
  ValueChanged<double>? onBodyBottomPadding,
}) {
  return MaterialApp(
    home: Scaffold(
      backgroundColor: DashColors.bg,
      extendBody: true,
      body: Builder(
        builder: (context) {
          onBodyBottomPadding?.call(MediaQuery.paddingOf(context).bottom);
          return const SizedBox.expand();
        },
      ),
      bottomNavigationBar: DashFloatingNav(
        items: items,
        selectedIndex: selected,
        onSelect: onSelect ?? (_) {},
      ),
    ),
  );
}

/// Etiquetas de los ítems marcados como seleccionados.
List<String> _seleccionados(WidgetTester tester) => tester
    .widgetList<DashNavItem>(find.byType(DashNavItem))
    .where((i) => i.selected)
    .map((i) => i.label)
    .toList();

void main() {
  testWidgets('tocar un destino devuelve su índice sin contar la acción', (
    tester,
  ) async {
    int? elegido;
    await tester.pumpWidget(
      _app(
        items: [_inicio, _agendar, _escanear(), _misClases],
        onSelect: (i) => elegido = i,
      ),
    );

    await tester.tap(find.text('Agendar'));
    expect(elegido, 1);
    await tester.tap(find.text('Mis Clases'));
    expect(elegido, 2);
  });

  testWidgets('la acción se ejecuta y no cambia de pestaña', (tester) async {
    var escaneos = 0;
    int? elegido;
    await tester.pumpWidget(
      _app(
        items: [_inicio, _agendar, _escanear(() => escaneos++), _misClases],
        onSelect: (i) => elegido = i,
      ),
    );

    await tester.tap(find.text('Escanear'));
    expect(escaneos, 1);
    expect(elegido, isNull);
  });

  testWidgets('la selección salta la acción', (tester) async {
    final items = [_inicio, _agendar, _escanear(), _misClases];
    await tester.pumpWidget(_app(items: items, selected: 1));
    expect(_seleccionados(tester), ['Agendar']);

    await tester.pumpWidget(_app(items: items, selected: 2));
    expect(_seleccionados(tester), ['Mis Clases']);
  });

  // Regresión: con 3 pestañas y un botón central, el QR tapaba "Agendar" y
  // quedaba un hueco a la derecha. Se prueba con y sin la pestaña Pagos.
  for (final (nombre, items) in [
    ('3 pestañas + escanear', [_inicio, _agendar, _escanear(), _misClases]),
    (
      '4 pestañas + escanear',
      [_inicio, _agendar, _escanear(), _misClases, _pagos],
    ),
  ]) {
    for (final ancho in [320.0, 375.0, 440.0]) {
      testWidgets('$nombre: ítems parejos y sin solaparse a $ancho pt', (
        tester,
      ) async {
        tester.view.physicalSize = Size(ancho, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_app(items: items));

        final rects = [
          for (var i = 0; i < items.length; i++)
            tester.getRect(find.byType(DashNavItem).at(i)),
        ];
        for (var i = 1; i < rects.length; i++) {
          expect(
            rects[i].left,
            greaterThanOrEqualTo(rects[i - 1].right - 0.01),
          );
          expect(rects[i].width, closeTo(rects[0].width, 0.01));
        }
        // Mismo aire a ambos lados.
        expect(rects.first.left, closeTo(ancho - rects.last.right, 0.01));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('el cuerpo recibe como padding inferior la altura de la barra', (
    tester,
  ) async {
    double? padding;
    await tester.pumpWidget(
      _app(
        items: const [_inicio, _agendar, _misClases],
        onBodyBottomPadding: (p) => padding = p,
      ),
    );
    await tester.pump();

    final barra = tester.getSize(find.byType(DashFloatingNav)).height;
    expect(padding, closeTo(barra, 0.5));
    expect(barra, DashFloatingNav.totalHeight(0));
  });

  test('totalHeight crece con el inset inferior', () {
    expect(
      DashFloatingNav.totalHeight(34),
      greaterThan(DashFloatingNav.totalHeight(0)),
    );
  });
}
