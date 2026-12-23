import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/dashboard_plan_card.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/dashboard_top_bar.dart';

import '../pagos/pagos_test_fonts.dart';

void _ancho(WidgetTester tester, double ancho) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(ancho, 800);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// true si el texto se dibuja entero, sin puntos suspensivos.
bool _cabeEntero(WidgetTester tester, String texto) {
  final p = tester.renderObject<RenderParagraph>(find.text(texto));
  return !p.didExceedMaxLines &&
      p.size.width + 0.5 >= p.getMaxIntrinsicWidth(double.infinity);
}

/// La barra con acciones del mismo tamaño que la campana y el perfil reales.
Widget _barra(String nombre) => MaterialApp(
  home: Scaffold(
    appBar: DashboardTopBar(
      nombre: nombre,
      campana: const SizedBox(width: 48, height: 48),
      perfil: const SizedBox(width: 46, height: 46),
    ),
  ),
);

Widget _tarjeta({
  required bool estaActivo,
  required String? estado,
  VoidCallback? onEstadoTap,
}) => MaterialApp(
  home: Scaffold(
    backgroundColor: const Color(0xFF0F0F0F),
    body: Padding(
      padding: const EdgeInsets.all(18),
      child: DashboardPlanCard(
        planNombre: 'Plan Ilimitado',
        clasesRestantes: 12,
        vigenciaHasta: '23/01/2027',
        estaActivo: estaActivo,
        membershipStatus: estado,
        onEstadoTap: onEstadoTap ?? () {},
      ),
    ),
  ),
);

void main() {
  setUpAll(cargarFuentesReales);

  group('barra superior del inicio', () {
    for (final ancho in [360.0, 375.0, 393.0]) {
      testWidgets('con $ancho de ancho el nombre se lee entero', (
        tester,
      ) async {
        _ancho(tester, ancho);
        await tester.pumpWidget(_barra('Francisco Poveda'));
        expect(find.text('FRANCISCO'), findsOneWidget);
        expect(_cabeEntero(tester, 'FRANCISCO'), isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('el estado de la membresía no va en la barra', (tester) async {
      _ancho(tester, 393);
      await tester.pumpWidget(_barra('Exequiel'));
      expect(find.byType(MembershipStatusChip), findsNothing);
    });
  });

  group('tarjeta del plan', () {
    testWidgets('muestra el estado de la membresía y al tocarlo avisa', (
      tester,
    ) async {
      _ancho(tester, 375);
      var toques = 0;
      await tester.pumpWidget(
        _tarjeta(
          estaActivo: true,
          estado: 'active',
          onEstadoTap: () => toques++,
        ),
      );
      expect(find.text('TU MEMBRESÍA'), findsOneWidget);
      expect(find.text('Activa'), findsOneWidget);
      expect(find.text('Plan Ilimitado'), findsOneWidget);

      await tester.tap(find.byType(MembershipStatusChip));
      expect(toques, 1);
    });

    const estados = <String?, String>{
      'expired': 'Vencida',
      'inactive': 'Vencida',
      'pending': 'Pendiente',
      'none': 'Sin activar',
      null: 'Sin activar',
    };
    for (final e in estados.entries) {
      testWidgets('estado ${e.key}: ${e.value}', (tester) async {
        _ancho(tester, 375);
        await tester.pumpWidget(_tarjeta(estaActivo: false, estado: e.key));
        expect(find.text(e.value), findsOneWidget);
      });
    }

    testWidgets('cabe en 360 de ancho', (tester) async {
      _ancho(tester, 360);
      await tester.pumpWidget(_tarjeta(estaActivo: false, estado: 'pending'));
      expect(tester.takeException(), isNull);
    });
  });
}
