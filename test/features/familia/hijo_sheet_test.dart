import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ayutthaya_camp/features/familia/models/hijo.dart';
import 'package:ayutthaya_camp/features/familia/presentation/widgets/hijo_sheet.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

void main() {
  final hoy = DateTime(2026, 12, 28);

  Future<DatosHijo?> abrir(WidgetTester tester, {Hijo? inicial}) async {
    DatosHijo? resultado;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                resultado = await showModalBottomSheet<DatosHijo>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SingleChildScrollView(
                    child: HijoSheet(inicial: inicial, ahora: () => hoy),
                  ),
                );
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return resultado;
  }

  testWidgets('no guarda sin nombre y muestra el motivo', (tester) async {
    await abrir(tester);
    expect(find.text('AGREGAR HIJO/A'), findsOneWidget);
    await tester.tap(find.text('GUARDAR'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe el nombre'), findsOneWidget);
    expect(find.byType(HijoSheet), findsOneWidget, reason: 'sigue abierta');
  });

  testWidgets('con datos iniciales exige sexo y luego devuelve los datos', (
    tester,
  ) async {
    final inicial = Hijo.fromDoc('h1', {
      'nombre': 'Mateo',
      'apellido': 'Rojas',
      'birthDate': Timestamp.fromDate(DateTime(2018, 3, 14)),
    });
    DatosHijo? resultado;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                resultado = await showModalBottomSheet<DatosHijo>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SingleChildScrollView(
                    child: HijoSheet(inicial: inicial, ahora: () => hoy),
                  ),
                );
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('EDITAR HIJO/A'), findsOneWidget);
    expect(find.text('14/03/2018'), findsOneWidget);

    await tester.tap(find.text('GUARDAR'));
    await tester.pumpAndSettle();
    expect(find.text('¿CÓMO SE REPRESENTA?'), findsOneWidget);
    expect(find.text('Elige su peleador'), findsOneWidget);

    await tester.tap(find.text('PELEADOR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GUARDAR'));
    await tester.pumpAndSettle();
    expect(resultado, isNotNull);
    expect(resultado!.nombre, 'Mateo');
    expect(resultado!.apellido, 'Rojas');
    expect(resultado!.sexo, SexoAlumno.hombre);
    expect(resultado!.nacimiento, DateTime(2018, 3, 14));
  });
}
