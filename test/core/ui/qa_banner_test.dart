import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/qa_banner.dart';

void main() {
  Widget app({required bool activo, VoidCallback? onTap}) => MaterialApp(
    // Sin la cinta DEBUG de Flutter, que también es un Banner.
    debugShowCheckedModeBanner: false,
    builder: (context, child) => QaBanner(activo: activo, child: child!),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: TextButton(onPressed: onTap, child: const Text('Logo')),
      ),
    ),
  );

  testWidgets('en QA muestra la cinta y deja tocar lo de abajo', (
    tester,
  ) async {
    var toques = 0;
    await tester.pumpWidget(app(activo: true, onTap: () => toques++));
    expect(tester.widget<Banner>(find.byType(Banner)).message, 'QA');
    await tester.tap(find.text('Logo'));
    expect(toques, 1);
  });

  testWidgets('en producción no hay cinta', (tester) async {
    await tester.pumpWidget(app(activo: false));
    expect(find.byType(Banner), findsNothing);
  });
}
