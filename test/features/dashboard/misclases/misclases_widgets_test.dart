import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/misclases_logic.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/misclases_widgets.dart';

import 'misclases_test_fonts.dart';

Booking _reserva({
  String hora = '19:00',
  String instructor = 'Felipe Román',
  String tipo = 'Muay Thai',
  DateTime? dia,
  BookingStatus status = BookingStatus.confirmed,
}) => Booking(
  id: 'b1',
  userId: 'u1',
  userName: 'Ana',
  userEmail: 'ana@test.cl',
  scheduleId: 's1',
  scheduleTime: hora,
  scheduleType: tipo,
  instructor: instructor,
  classDate: dia ?? DateTime(2026, 12, 21),
  status: status,
  createdAt: DateTime(2026, 12, 1),
);

AccionesReserva _acciones({
  AccionConfirmar confirmar = AccionConfirmar.oculta,
  String? desde,
  AccionCancelar cancelar = AccionCancelar.oculta,
}) => AccionesReserva(
  confirmar: confirmar,
  disponibleDesde: desde,
  cancelar: cancelar,
  horasParaClase: 30,
);

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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

void main() {
  setUpAll(cargarFuentesReales);

  group('chip de estado', () {
    testWidgets('cada estado muestra su texto en mayúsculas', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              for (final e in EstadoReserva.values) MisClasesStatusChip(e),
            ],
          ),
        ),
      );

      for (final e in EstadoReserva.values) {
        expect(find.text(textoEstado(e).toUpperCase()), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('colores: naranja, verde, rojo, gris y ámbar', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          const Column(
            children: [
              MisClasesStatusChip(EstadoReserva.agendada),
              MisClasesStatusChip(EstadoReserva.asistio),
              MisClasesStatusChip(EstadoReserva.noAsistio),
              MisClasesStatusChip(EstadoReserva.cancelada),
              MisClasesStatusChip(EstadoReserva.porAprobar),
              MisClasesStatusChip(EstadoReserva.rechazada),
            ],
          ),
        ),
      );

      Color color(String t) => tester.widget<Text>(find.text(t)).style!.color!;
      expect(color('AGENDADA'), const Color(0xFFFF9A55));
      expect(color('ASISTIÓ'), const Color(0xFF34D399));
      expect(color('NO ASISTIÓ'), const Color(0xFFF87171));
      expect(color('RECHAZADA'), const Color(0xFFF87171));
      expect(color('POR APROBAR'), const Color(0xFFFBBF24));
      // Cancelada: gris translúcido, distinto de los demás.
      expect(color('CANCELADA').a, lessThan(1));
    });
  });

  group('bloque de fecha', () {
    testWidgets('día de la semana, número y mes', (tester) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(MisClasesDateBlock(fecha: DateTime(2026, 12, 21))),
      );
      expect(find.text('LUN'), findsOneWidget);
      expect(find.text('21'), findsOneWidget);
      expect(find.text('DIC'), findsOneWidget);
    });

    testWidgets('hoy lleva velo naranja; otro día no', (tester) async {
      _telefono(tester);
      BoxDecoration deco() {
        final bloque = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(MisClasesDateBlock),
                matching: find.byType(Container),
              )
              .first,
        );
        return bloque.decoration! as BoxDecoration;
      }

      await tester.pumpWidget(
        _app(MisClasesDateBlock(fecha: DateTime(2026, 12, 21), esHoy: true)),
      );
      expect(deco().gradient, isNotNull);
      expect((deco().border as Border).top.color.a, greaterThan(0.5));

      await tester.pumpWidget(
        _app(MisClasesDateBlock(fecha: DateTime(2026, 12, 22))),
      );
      expect(deco().gradient, isNull);
    });
  });

  group('tarjeta', () {
    Widget tarjeta({
      Booking? booking,
      EstadoReserva estado = EstadoReserva.agendada,
      AccionesReserva? acciones,
      bool esHoy = false,
      bool confirmando = false,
      VoidCallback? onConfirm,
      VoidCallback? onCancel,
    }) => _app(
      MisClasesCard(
        booking: booking ?? _reserva(),
        estado: estado,
        acciones: acciones ?? _acciones(),
        esHoy: esHoy,
        confirmando: confirmando,
        onConfirm: onConfirm,
        onCancel: onCancel,
      ),
    );

    testWidgets(
      'hora grande en 24 h, tipo, instructor con iniciales y un chip',
      (tester) async {
        _telefono(tester);
        await tester.pumpWidget(tarjeta(booking: _reserva(hora: '7:00')));

        expect(find.text('07:00'), findsOneWidget);
        expect(find.text('MUAY THAI'), findsOneWidget);
        expect(find.text('Felipe Román'), findsOneWidget);
        expect(find.text('FR'), findsOneWidget);
        expect(find.byType(MisClasesStatusChip), findsOneWidget);
        expect(find.text('AGENDADA'), findsOneWidget);
        // Sin acciones: ni botones ni notas.
        expect(find.byType(DashButton), findsNothing);
        expect(find.byType(MisClasesActionButton), findsNothing);
      },
    );

    testWidgets('confirmar habilitado: botón principal que avisa al tocarlo', (
      tester,
    ) async {
      _telefono(tester);
      var confirmadas = 0;
      await tester.pumpWidget(
        tarjeta(
          acciones: _acciones(confirmar: AccionConfirmar.habilitada),
          onConfirm: () => confirmadas++,
        ),
      );

      expect(find.text('CONFIRMAR ASISTENCIA'), findsOneWidget);
      await tester.tap(find.text('CONFIRMAR ASISTENCIA'));
      expect(confirmadas, 1);
    });

    testWidgets('confirmar bloqueado: candado, hora y no responde al toque', (
      tester,
    ) async {
      _telefono(tester);
      var confirmadas = 0;
      await tester.pumpWidget(
        tarjeta(
          esHoy: true,
          acciones: _acciones(
            confirmar: AccionConfirmar.bloqueada,
            desde: '18:45',
            cancelar: AccionCancelar.noDisponible,
          ),
          onConfirm: () => confirmadas++,
        ),
      );

      expect(find.text('DISPONIBLE DESDE LAS 18:45'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      expect(
        find.text('Cancelación no disponible (menos de 24 h)'),
        findsOneWidget,
      );
      expect(find.text('CANCELAR RESERVA'), findsNothing);
      await tester.tap(find.text('DISPONIBLE DESDE LAS 18:45'));
      expect(confirmadas, 0);
    });

    testWidgets('cancelar habilitado: botón discreto que avisa al tocarlo', (
      tester,
    ) async {
      _telefono(tester);
      var canceladas = 0;
      await tester.pumpWidget(
        tarjeta(
          acciones: _acciones(cancelar: AccionCancelar.habilitada),
          onCancel: () => canceladas++,
        ),
      );

      expect(find.text('CANCELAR RESERVA'), findsOneWidget);
      expect(
        find.text('Cancelación no disponible (menos de 24 h)'),
        findsNothing,
      );
      await tester.tap(find.text('CANCELAR RESERVA'));
      expect(canceladas, 1);
    });

    testWidgets('confirmando: spinner y el botón no responde', (tester) async {
      _telefono(tester);
      var confirmadas = 0;
      await tester.pumpWidget(
        tarjeta(
          confirmando: true,
          acciones: _acciones(confirmar: AccionConfirmar.habilitada),
          onConfirm: () => confirmadas++,
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('CONFIRMAR ASISTENCIA'), findsNothing);
      await tester.tap(find.byType(MisClasesActionButton));
      expect(confirmadas, 0);
    });
  });

  group('estados vacío y error', () {
    testWidgets('cada pestaña tiene su mensaje', (tester) async {
      _telefono(tester);
      for (final tab in MisClasesTab.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: MisClasesEmptyState(tab: tab)),
          ),
        );
        expect(find.text(mensajeVacio(tab)), findsOneWidget);
      }
    });

    testWidgets('error amable; la pista del índice solo si falta', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: MisClasesErrorState())),
      );
      expect(find.text('Error al cargar clases'), findsOneWidget);
      expect(
        find.textContaining('No pudimos cargar tus clases'),
        findsOneWidget,
      );
      expect(find.textContaining('Necesitas crear un índice'), findsNothing);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: MisClasesErrorState(faltaIndice: true)),
        ),
      );
      expect(find.textContaining('Necesitas crear un índice'), findsOneWidget);
    });
  });

  group('diseño angosto', () {
    for (final ancho in [320.0, 375.0]) {
      testWidgets('sin overflow a $ancho pt', (tester) async {
        _telefono(tester, ancho: ancho, alto: 900);
        await tester.pumpWidget(
          _app(
            Column(
              children: [
                MisClasesCard(
                  booking: _reserva(
                    instructor: 'Francisco Alejandro Poveda Contreras',
                    tipo: 'Muay Thai Avanzado Competición',
                  ),
                  estado: EstadoReserva.noConfirmada,
                  acciones: _acciones(
                    confirmar: AccionConfirmar.bloqueada,
                    desde: '18:45',
                    cancelar: AccionCancelar.noDisponible,
                  ),
                  esHoy: true,
                ),
                MisClasesCard(
                  booking: _reserva(dia: DateTime(2026, 9, 30)),
                  estado: EstadoReserva.porAprobar,
                  acciones: _acciones(
                    confirmar: AccionConfirmar.habilitada,
                    cancelar: AccionCancelar.habilitada,
                  ),
                ),
                const MisClasesGroupLabel('Miércoles 24 de septiembre 2025'),
              ],
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
