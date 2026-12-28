import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ayutthaya_camp/features/familia/models/hijo.dart';
import 'package:ayutthaya_camp/features/familia/presentation/widgets/perfil_selector.dart';

void main() {
  final hijos = [
    Hijo.fromDoc('h1', {'nombre': 'Mateo', 'apellido': 'Rojas'}),
    Hijo.fromDoc('h2', {'nombre': 'Antonia'}),
  ];

  test('opcionesDePerfil: YO primero y un hijo por chip', () {
    final opciones = opcionesDePerfil(
      uid: 'ana',
      nombrePropio: 'Camila Rojas',
      hijos: hijos,
    );
    expect(opciones.map((o) => o.etiqueta), ['YO', 'MATEO', 'ANTONIA']);
    expect(opciones.map((o) => o.id), ['ana', 'h1', 'h2']);
    expect(opciones.first.iniciales, 'CR');
    expect(opciones[1].iniciales, 'MR');
  });

  testWidgets('muestra los chips y avisa el id elegido', (tester) async {
    String? elegido;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PerfilSelector(
            opciones: opcionesDePerfil(
              uid: 'ana',
              nombrePropio: 'Camila',
              hijos: hijos,
            ),
            activoId: 'ana',
            onSelect: (id) => elegido = id,
          ),
        ),
      ),
    );
    expect(find.text('YO'), findsOneWidget);
    expect(find.text('MATEO'), findsOneWidget);
    await tester.tap(find.text('MATEO'));
    expect(elegido, 'h1');
  });
}
