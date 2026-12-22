import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_nav.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

const _items = [
  DashNavEntry(icon: Icons.home_rounded, label: 'Inicio'),
  DashNavEntry(icon: Icons.calendar_month_rounded, label: 'Agendar'),
  DashNavEntry(icon: Icons.fitness_center, label: 'Mis Clases'),
];

Widget _app({
  int selected = 0,
  ValueChanged<int>? onSelect,
  VoidCallback? onCenter,
  List<DashNavEntry> items = _items,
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
        onCenterTap: onCenter,
      ),
    ),
  );
}

void main() {
  testWidgets('muestra todos los destinos y responde al toque', (tester) async {
    int? elegido;
    await tester.pumpWidget(_app(onSelect: (i) => elegido = i));

    for (final e in _items) {
      expect(find.text(e.label), findsOneWidget);
    }
    await tester.tap(find.text('Mis Clases'));
    expect(elegido, 2);
  });

  testWidgets('sin botón central cuando onCenterTap es null', (tester) async {
    await tester.pumpWidget(_app());
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsNothing);
  });

  testWidgets('el botón central aparece y responde', (tester) async {
    var toques = 0;
    await tester.pumpWidget(_app(onCenter: () => toques++));

    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.qr_code_scanner_rounded));
    expect(toques, 1);
  });

  testWidgets('con botón central reparte los destinos a ambos lados', (
    tester,
  ) async {
    await tester.pumpWidget(_app(onCenter: () {}));

    final centro = tester.getCenter(find.byIcon(Icons.qr_code_scanner_rounded));
    final inicio = tester.getCenter(find.text('Inicio'));
    final agendar = tester.getCenter(find.text('Agendar'));
    final misClases = tester.getCenter(find.text('Mis Clases'));

    // Mitad (redondeada hacia arriba) a la izquierda, el resto a la derecha.
    expect(inicio.dx < centro.dx, isTrue);
    expect(agendar.dx < centro.dx, isTrue);
    expect(misClases.dx > centro.dx, isTrue);
  });

  testWidgets('el cuerpo recibe como padding inferior la altura de la barra', (
    tester,
  ) async {
    double? padding;
    await tester.pumpWidget(
      _app(onCenter: () {}, onBodyBottomPadding: (p) => padding = p),
    );
    await tester.pump();

    final barra = tester.getSize(find.byType(DashFloatingNav)).height;
    expect(padding, closeTo(barra, 0.5));
    expect(barra, DashFloatingNav.totalHeight(0, withCenter: true));
  });

  test('totalHeight crece con el inset inferior y con el botón central', () {
    expect(
      DashFloatingNav.totalHeight(34, withCenter: true),
      greaterThan(DashFloatingNav.totalHeight(0, withCenter: true)),
    );
    expect(
      DashFloatingNav.totalHeight(0, withCenter: true),
      greaterThan(DashFloatingNav.totalHeight(0)),
    );
  });

  testWidgets('5 destinos sin botón central no desbordan en 320 pt', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        items: const [
          DashNavEntry(icon: Icons.grid_view_rounded, label: 'Inicio'),
          DashNavEntry(icon: Icons.people_outline, label: 'Alumnos'),
          DashNavEntry(icon: Icons.fitness_center, label: 'Clases'),
          DashNavEntry(icon: Icons.bar_chart, label: 'Reportes'),
          DashNavEntry(icon: Icons.person_outline, label: 'Perfil'),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
