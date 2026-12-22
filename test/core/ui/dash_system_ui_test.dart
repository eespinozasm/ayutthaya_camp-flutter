import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_system_ui.dart';

void main() {
  test('las barras del sistema son transparentes con iconos claros', () {
    expect(kDashSystemUiStyle.statusBarColor, Colors.transparent);
    expect(kDashSystemUiStyle.systemNavigationBarColor, Colors.transparent);
    expect(kDashSystemUiStyle.statusBarIconBrightness, Brightness.light);
    expect(
      kDashSystemUiStyle.systemNavigationBarIconBrightness,
      Brightness.light,
    );
    // iOS: Brightness.dark significa iconos claros.
    expect(kDashSystemUiStyle.statusBarBrightness, Brightness.dark);
    expect(kDashSystemUiStyle.systemNavigationBarContrastEnforced, isFalse);
  });

  testWidgets('configureDashSystemUi pide edge-to-edge a la plataforma', (
    tester,
  ) async {
    final llamadas = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        llamadas.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await configureDashSystemUi();

    final modo = llamadas.firstWhere(
      (c) => c.method == 'SystemChrome.setEnabledSystemUIMode',
    );
    expect(modo.arguments, 'SystemUiMode.edgeToEdge');
  });
}
