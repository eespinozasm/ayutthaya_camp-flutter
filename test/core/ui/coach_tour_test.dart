import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/coach_tour.dart';

const _pasos = [
  TourStep(objetivo: 'a', titulo: 'Paso A', texto: 'Texto A'),
  TourStep(objetivo: 'b', titulo: 'Paso B', texto: 'Texto B'),
  TourStep(objetivo: 'c', titulo: 'Paso C', texto: 'Texto C'),
];

class _Registro {
  final terminados = <bool>[];
  int repeticiones = 0;
  int toquesDebajo = 0;
}

void _pantalla(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(
  _Registro registro, {
  bool visto = false,
  bool conA = true,
  bool conB = true,
  double separacion = 40,
  double escalaTexto = 1,
}) {
  return MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(escalaTexto)),
      child: child!,
    ),
    home: TourHost(
      pasos: _pasos,
      yaVisto: () async => visto,
      alTerminar: ({required saltado}) async =>
          registro.terminados.add(saltado),
      antesDeRepetir: () => registro.repeticiones++,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              if (conA)
                TourTarget(
                  id: 'a',
                  child: GestureDetector(
                    onTap: () => registro.toquesDebajo++,
                    child: const SizedBox(
                      height: 60,
                      width: 200,
                      child: Text('Elemento A'),
                    ),
                  ),
                ),
              SizedBox(height: separacion),
              if (conB)
                const TourTarget(
                  id: 'b',
                  child: SizedBox(height: 60, width: 200),
                ),
              SizedBox(height: separacion),
              const TourTarget(
                id: 'c',
                child: SizedBox(height: 60, width: 200),
              ),
              const SizedBox(height: 40),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => TourHost.maybeOf(context)!.iniciar(),
                  child: const Text('Repetir'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('la primera vez se abre solo y avanza hasta el final', (
    tester,
  ) async {
    final registro = _Registro();
    await tester.pumpWidget(_app(registro));
    await tester.pumpAndSettle();

    expect(find.text('Paso A'), findsOneWidget);
    expect(find.text('1 DE 3'), findsOneWidget);
    expect(find.text('SIGUIENTE'), findsOneWidget);
    expect(find.text('Saltar'), findsOneWidget);
    expect(find.text('ATRÁS'), findsNothing);

    await tester.tap(find.text('SIGUIENTE'));
    await tester.pumpAndSettle();
    expect(find.text('Paso B'), findsOneWidget);

    await tester.tap(find.text('SIGUIENTE'));
    await tester.pumpAndSettle();
    expect(find.text('Paso C'), findsOneWidget);
    expect(find.text('SIGUIENTE'), findsNothing);
    expect(registro.terminados, isEmpty);

    await tester.tap(find.text('LISTO'));
    await tester.pumpAndSettle();
    expect(find.text('Paso C'), findsNothing);
    expect(registro.terminados, [false]);
  });

  testWidgets('Atrás vuelve al paso anterior', (tester) async {
    await tester.pumpWidget(_app(_Registro()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SIGUIENTE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ATRÁS'));
    await tester.pumpAndSettle();
    expect(find.text('Paso A'), findsOneWidget);
  });

  testWidgets('Saltar lo cierra y lo deja registrado como saltado', (
    tester,
  ) async {
    final registro = _Registro();
    await tester.pumpWidget(_app(registro));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saltar'));
    await tester.pumpAndSettle();
    expect(find.text('Paso A'), findsNothing);
    expect(registro.terminados, [true]);
  });

  testWidgets('quien ya lo vio no lo ve, pero puede repetirlo', (tester) async {
    final registro = _Registro();
    await tester.pumpWidget(_app(registro, visto: true));
    await tester.pumpAndSettle();
    expect(find.text('Paso A'), findsNothing);

    await tester.tap(find.text('Repetir'));
    await tester.pumpAndSettle();
    expect(find.text('Paso A'), findsOneWidget);
    expect(registro.repeticiones, 1);

    await tester.tap(find.text('Saltar'));
    await tester.pumpAndSettle();
    // Repetirlo no cambia lo que ya estaba guardado.
    expect(registro.terminados, isEmpty);
  });

  testWidgets('omite los pasos cuyo elemento no está en pantalla', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_Registro(), conB: false));
    await tester.pumpAndSettle();
    expect(find.text('1 DE 2'), findsOneWidget);
    await tester.tap(find.text('SIGUIENTE'));
    await tester.pumpAndSettle();
    expect(find.text('Paso C'), findsOneWidget);
  });

  testWidgets('espera a que aparezca el primer elemento', (tester) async {
    final registro = _Registro();
    await tester.pumpWidget(_app(registro, conA: false));
    await tester.pumpAndSettle();
    expect(find.textContaining('Paso'), findsNothing);

    await tester.pumpWidget(_app(registro));
    await tester.pumpAndSettle();
    expect(find.text('Paso A'), findsOneWidget);
  });

  testWidgets('con el recorrido abierto no se toca lo de abajo', (
    tester,
  ) async {
    final registro = _Registro();
    await tester.pumpWidget(_app(registro));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('Elemento A')));
    await tester.pumpAndSettle();
    expect(registro.toquesDebajo, 0);
    expect(find.text('Paso A'), findsOneWidget);
  });

  testWidgets('desplaza la pantalla hasta un elemento que no se ve', (
    tester,
  ) async {
    _pantalla(tester, const Size(375, 667));
    await tester.pumpWidget(_app(_Registro(), separacion: 700));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SIGUIENTE'));
    await tester.pumpAndSettle();

    final b = tester.getRect(
      find.byWidgetPredicate((w) => w is TourTarget && w.id == 'b'),
    );
    expect(b.top, greaterThanOrEqualTo(0));
    expect(b.bottom, lessThanOrEqualTo(667));
  });

  testWidgets('el botón atrás del teléfono retrocede y luego cierra', (
    tester,
  ) async {
    final registro = _Registro();
    await tester.pumpWidget(_app(registro));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SIGUIENTE'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Paso A'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Paso A'), findsNothing);
    expect(registro.terminados, [true]);
  });

  for (final (size, escala) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(667, 375), 1.0),
    (Size(1280, 800), 1.0),
  ]) {
    testWidgets('la tarjeta cabe en $size con texto x$escala', (tester) async {
      _pantalla(tester, size);
      await tester.pumpWidget(_app(_Registro(), escalaTexto: escala));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        final r = tester.getRect(find.byKey(const ValueKey('tour-tarjeta')));
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.top, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(size.width));
        expect(r.bottom, lessThanOrEqualTo(size.height));
        if (i < 2) {
          await tester.ensureVisible(find.text('SIGUIENTE'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('SIGUIENTE'));
          await tester.pumpAndSettle();
        }
      }
      expect(tester.takeException(), isNull);
    });
  }
}
