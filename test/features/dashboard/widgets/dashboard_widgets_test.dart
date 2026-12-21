import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/dashboard/domain/dashboard_logic.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/class_summary_card.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/next_class_hero.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/week_strip.dart';

Booking _claseEn(
  Duration desde, {
  BookingStatus status = BookingStatus.confirmed,
}) {
  final inicio = DateTime.now().add(desde);
  return Booking(
    userId: 'u1',
    userName: 'Alumno',
    userEmail: 'a@a.cl',
    scheduleId: 's1',
    scheduleTime:
        '${inicio.hour.toString().padLeft(2, '0')}:${inicio.minute.toString().padLeft(2, '0')}',
    scheduleType: 'Muay Thai',
    instructor: 'Felipe Román',
    classDate: DateTime(inicio.year, inicio.month, inicio.day),
    status: status,
    createdAt: DateTime.now(),
  );
}

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: const Color(0xFF0F0F0F),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: child,
    ),
  ),
);

Future<void> _tamano(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1320, 2868);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

void main() {
  group('NextClassHero', () {
    testWidgets('clase de hoy antes de la ventana: botón bloqueado con hora', (
      tester,
    ) async {
      await _tamano(tester);
      final b = _claseEn(const Duration(hours: 2));
      await tester.pumpWidget(
        _app(
          NextClassHero(
            booking: b,
            esHoy: true,
            esPrimeraClaseDelDia: false,
            primeraVez: false,
            onConfirm: () {},
            onAgendar: () {},
          ),
        ),
      );

      expect(find.text('MUAY THAI'), findsOneWidget);
      expect(find.text('Felipe Román'), findsOneWidget);
      expect(find.textContaining('Disponible desde las'), findsOneWidget);
      expect(find.text('Confirmar asistencia'), findsNothing);
      expect(find.textContaining('HOY · EN'), findsOneWidget);
    });

    testWidgets('ventana abierta: botón Confirmar dispara onConfirm', (
      tester,
    ) async {
      await _tamano(tester);
      var confirmado = 0;
      await tester.pumpWidget(
        _app(
          NextClassHero(
            booking: _claseEn(const Duration(minutes: 5)),
            esHoy: true,
            esPrimeraClaseDelDia: false,
            primeraVez: false,
            onConfirm: () => confirmado++,
            onAgendar: () {},
          ),
        ),
      );

      await tester.tap(find.text('Confirmar asistencia'));
      expect(confirmado, 1);
    });

    testWidgets('asistencia ya confirmada muestra el estado, sin botón', (
      tester,
    ) async {
      await _tamano(tester);
      final b = _claseEn(
        const Duration(minutes: 5),
        status: BookingStatus.pendingApproval,
      );
      await tester.pumpWidget(
        _app(
          NextClassHero(
            booking: b,
            esHoy: true,
            esPrimeraClaseDelDia: false,
            primeraVez: false,
            onConfirm: () {},
            onAgendar: () {},
          ),
        ),
      );

      expect(find.text('Esperando aprobación'), findsOneWidget);
      expect(find.text('Confirmar asistencia'), findsNothing);
    });

    testWidgets('próxima clase de otro día no ofrece confirmar', (
      tester,
    ) async {
      await _tamano(tester);
      await tester.pumpWidget(
        _app(
          NextClassHero(
            booking: _claseEn(const Duration(days: 1, hours: 1)),
            esHoy: false,
            esPrimeraClaseDelDia: false,
            primeraVez: false,
            onConfirm: () {},
            onAgendar: () {},
          ),
        ),
      );

      expect(find.textContaining('PRÓXIMA ·'), findsOneWidget);
      expect(
        find.text('Podrás confirmar tu asistencia ese día'),
        findsOneWidget,
      );
    });

    testWidgets('sin clases: invita a agendar y dispara onAgendar', (
      tester,
    ) async {
      await _tamano(tester);
      var agendar = 0;
      await tester.pumpWidget(
        _app(
          NextClassHero(
            booking: null,
            esHoy: false,
            esPrimeraClaseDelDia: false,
            primeraVez: true,
            onConfirm: () {},
            onAgendar: () => agendar++,
          ),
        ),
      );

      expect(find.textContaining('CON LA PRIMERA CLASE'), findsOneWidget);
      await tester.tap(find.text('AGENDAR CLASE'));
      expect(agendar, 1);
    });
  });

  group('ClassSummaryCard', () {
    testWidgets('muestra las tres cifras y el enlace al historial', (
      tester,
    ) async {
      await _tamano(tester);
      var abierto = 0;
      await tester.pumpWidget(
        _app(
          ClassSummaryCard(
            asistidas: 7,
            agendadas: 2,
            noAsistidas: 1,
            onVerHistorial: () => abierto++,
          ),
        ),
      );

      expect(find.text('7'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      await tester.tap(find.text('Ver historial'));
      expect(abierto, 1);
    });
  });

  group('WeekStrip', () {
    testWidgets('resume asistidas y agendadas de la semana', (tester) async {
      await _tamano(tester);
      final lunes = DateTime(2026, 12, 14);
      final dias = [
        for (var i = 0; i < 7; i++)
          DiaSemana(
            fecha: DateTime(lunes.year, lunes.month, lunes.day + i),
            letra: 'LMMJVSD'[i],
            estado: switch (i) {
              0 || 2 => EstadoDia.asistida,
              4 => EstadoDia.agendada,
              _ => EstadoDia.ninguno,
            },
            esHoy: i == 3,
          ),
      ];
      await tester.pumpWidget(_app(WeekStrip(dias: dias)));

      expect(find.text('2 asistidas · 1 agendada'), findsOneWidget);
      expect(find.text('L'), findsOneWidget);
    });

    testWidgets('semana vacía', (tester) async {
      await _tamano(tester);
      final dias = [
        for (var i = 0; i < 7; i++)
          DiaSemana(
            fecha: DateTime(2026, 12, 14 + i),
            letra: 'LMMJVSD'[i],
            estado: EstadoDia.ninguno,
            esHoy: false,
          ),
      ];
      await tester.pumpWidget(_app(WeekStrip(dias: dias)));
      expect(find.text('Sin clases esta semana'), findsOneWidget);
    });
  });
}
