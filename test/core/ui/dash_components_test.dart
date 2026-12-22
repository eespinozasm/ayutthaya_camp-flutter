import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(backgroundColor: DashColors.bg, body: child),
);

void main() {
  testWidgets('DashSegmented cambia de pestaña al tocar', (tester) async {
    var index = 0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => DashSegmented(
            labels: const ['Diario', 'Semanal', 'Mensual'],
            index: index,
            onChanged: (i) => setState(() => index = i),
          ),
        ),
      ),
    );

    await tester.tap(find.text('SEMANAL'));
    await tester.pump();
    expect(index, 1);
  });

  testWidgets('DashFilterChip muestra el conteo y responde al toque', (
    tester,
  ) async {
    var toques = 0;
    await tester.pumpWidget(
      _app(
        DashFilterChip(
          label: 'Activos',
          count: 60,
          dot: DashColors.green,
          onTap: () => toques++,
        ),
      ),
    );

    expect(find.text('60'), findsOneWidget);
    await tester.tap(find.text('Activos'));
    expect(toques, 1);
  });

  testWidgets('DashKpiCard renderiza cifra, unidad y subtítulo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const DashKpiCard(
          accent: DashColors.orange,
          label: 'Asistencias',
          value: '74',
          unit: '/180',
          sub: '41% de ocupación',
          chip: DashDeltaChip('+8%'),
        ),
      ),
    );

    expect(find.text('ASISTENCIAS'), findsOneWidget);
    expect(find.textContaining('74'), findsOneWidget);
    expect(find.text('41% de ocupación'), findsOneWidget);
    expect(find.text('+8%'), findsOneWidget);
  });

  testWidgets('DashDayStrip devuelve la fecha tocada', (tester) async {
    DateTime? elegido;
    final lunes = DateTime(2026, 12, 21);
    await tester.pumpWidget(
      _app(
        DashDayStrip(
          days: [
            for (var i = 0; i < 7; i++)
              DashDay(
                date: DateTime(lunes.year, lunes.month, lunes.day + i),
                label: dashWeekdayShort[i],
                selected: i == 0,
              ),
          ],
          onSelect: (d) => elegido = d,
        ),
      ),
    );

    await tester.tap(find.text('23'));
    expect(elegido, DateTime(2026, 12, 23));
  });

  test('dashFechaLarga formatea en español', () {
    expect(dashFechaLarga(DateTime(2026, 12, 21)), 'Lunes 21 de diciembre');
  });

  testWidgets('DashRoundButton muestra el contador', (tester) async {
    await tester.pumpWidget(
      _app(const DashRoundButton(icon: Icons.notifications, badge: 3)),
    );
    expect(find.text('3'), findsOneWidget);
  });
}
