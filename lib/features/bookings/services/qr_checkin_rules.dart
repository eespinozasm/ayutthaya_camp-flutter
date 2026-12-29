import '../../../core/services/attendance_window.dart';
import '../../schedules/models/publico_clase.dart';
import '../models/booking.dart';

/// Reglas puras del check-in por QR: qué clase le corresponde a un escaneo.

/// Una clase de hoy con su ventana para registrar asistencia.
class ClaseDeHoy {
  final String id;
  final String time;
  final String type;
  final String instructor;
  final DateTime inicio;
  final bool esPrimeraDelDia;
  final PublicoClase publico;

  const ClaseDeHoy({
    required this.id,
    required this.time,
    required this.type,
    required this.instructor,
    required this.inicio,
    this.esPrimeraDelDia = false,
    this.publico = PublicoClase.todos,
  });

  bool abierta(DateTime now) => AttendanceWindow.isOpen(
    inicio,
    esPrimeraClaseDelDia: esPrimeraDelDia,
    now: now,
  );

  bool cerrada(DateTime now) => AttendanceWindow.isClosed(
    inicio,
    esPrimeraClaseDelDia: esPrimeraDelDia,
    now: now,
  );
}

/// La reserva del alumno que manda para cada horario. Puede haber más de una
/// si canceló y volvió a reservar: gana la más avanzada.
Map<String, Booking> reservaPorHorario(Iterable<Booking> reservas) {
  int peso(Booking b) => switch (b.status) {
    BookingStatus.attended => 4,
    BookingStatus.confirmed || BookingStatus.pendingApproval => 3,
    BookingStatus.noShow || BookingStatus.rejected => 2,
    BookingStatus.cancelled => 1,
  };
  final porHorario = <String, Booking>{};
  for (final b in reservas) {
    final actual = porHorario[b.scheduleId];
    if (actual == null || peso(b) > peso(actual)) porHorario[b.scheduleId] = b;
  }
  return porHorario;
}

bool _sinDecidir(Booking? b) =>
    b?.status == BookingStatus.confirmed ||
    b?.status == BookingStatus.pendingApproval;

/// Clase abierta a la que corresponde el escaneo, o null si no hay ninguna.
/// Las ventanas de clases seguidas se superponen, así que en orden:
///  1. la que tiene reservada sin registrar (la que empezó antes);
///  2. una ya asistida, para que un segundo escaneo no le sume otra clase;
///  3. sin reserva, la que empieza o empezó más cerca de ahora.
ClaseDeHoy? claseParaEscaneo(
  Iterable<ClaseDeHoy> clases,
  Map<String, Booking> reservas,
  DateTime now,
) {
  final abiertas = clases.where((c) => c.abierta(now)).toList()
    ..sort((a, b) => a.inicio.compareTo(b.inicio));
  if (abiertas.isEmpty) return null;

  for (final c in abiertas) {
    if (_sinDecidir(reservas[c.id])) return c;
  }
  for (final c in abiertas) {
    if (reservas[c.id]?.status == BookingStatus.attended) return c;
  }
  Duration distancia(ClaseDeHoy c) => c.inicio.difference(now).abs();
  return abiertas.reduce((a, b) => distancia(b) < distancia(a) ? b : a);
}

/// Última clase de hoy ya cerrada en la que el alumno tenía reserva vigente,
/// para explicarle por qué el escaneo llegó tarde.
ClaseDeHoy? claseCerradaConReserva(
  Iterable<ClaseDeHoy> clases,
  Map<String, Booking> reservas,
  DateTime now,
) {
  final cerradas =
      clases
          .where(
            (c) =>
                c.cerrada(now) &&
                reservas[c.id] != null &&
                reservas[c.id]!.status != BookingStatus.cancelled,
          )
          .toList()
        ..sort((a, b) => b.inicio.compareTo(a.inicio));
  return cerradas.isEmpty ? null : cerradas.first;
}
