import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/auth/presentation/widgets/sexo_selector.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

Widget _app(Widget child) => MaterialApp(
  theme: ThemeData(brightness: Brightness.dark),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  group('SexoSelector', () {
    testWidgets('muestra etiqueta, dos opciones y la ayuda', (tester) async {
      await tester.pumpWidget(
        _app(
          SexoSelector(
            value: null,
            ayuda: 'Define qué clases puedes agendar.',
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.text('¿CÓMO TE REPRESENTAS?'), findsOneWidget);
      expect(find.text('PELEADORA'), findsOneWidget);
      expect(find.text('PELEADOR'), findsOneWidget);
      expect(find.text('Define qué clases puedes agendar.'), findsOneWidget);
    });

    testWidgets('tocar una opción avisa con el valor', (tester) async {
      SexoAlumno? elegido;
      await tester.pumpWidget(
        _app(SexoSelector(value: null, onChanged: (v) => elegido = v)),
      );
      await tester.tap(find.text('PELEADOR'));
      await tester.pump();
      expect(elegido, SexoAlumno.hombre);
    });

    testWidgets('dentro de un Form, validar sin valor muestra el error', (
      tester,
    ) async {
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(
        _app(
          Form(
            key: formKey,
            child: SexoSelector(value: null, onChanged: (_) {}),
          ),
        ),
      );
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Elige tu peleador'), findsOneWidget);
    });

    testWidgets('con valor, validar pasa y no hay error', (tester) async {
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(
        _app(
          Form(
            key: formKey,
            child: SexoSelector(value: SexoAlumno.mujer, onChanged: (_) {}),
          ),
        ),
      );
      expect(formKey.currentState!.validate(), isTrue);
      await tester.pump();
      expect(find.text('Elige tu peleador'), findsNothing);
    });
  });
}
