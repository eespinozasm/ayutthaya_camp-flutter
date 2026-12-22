import '../../../../core/services/ranking_service.dart';
import '../../../../core/ui/dash_components.dart';
import '../../../bookings/models/booking.dart';

/// Lógica pura del historial de clases de un alumno (vista admin): orden,
/// resumen, estado visible de cada reserva y agrupación por mes.

/// Estado visible de una reserva. Cada fila muestra UN solo chip.
enum HistorialEstado {
  asistio('Asistió'),
  noAsistio('No asistió'),
  rechazada('Rechazada'),
  porAprobar('Por aprobar'),
  cancelada('Cancelada'),
  sinResolver('Sin resolver'),
  agendada('Agendada');

  final String label;

  const HistorialEstado(this.label);
}

/// Estado que se muestra para [booking]. Una reserva confirmada cuyo día ya
/// pasó sin resolverse queda "Sin resolver"; si aún no llega, "Agendada".
///
/// [now] solo se inyecta en tests; por defecto usa la hora actual.
HistorialEstado estadoDeReserva(Booking booking, {DateTime? now}) {
  switch (booking.status) {
    case BookingStatus.attended:
      return HistorialEstado.asistio;
    case BookingStatus.noShow:
      return HistorialEstado.noAsistio;
    case BookingStatus.rejected:
      return HistorialEstado.rechazada;
    case BookingStatus.pendingApproval:
      return HistorialEstado.porAprobar;
    case BookingStatus.cancelled:
      return HistorialEstado.cancelada;
    case BookingStatus.confirmed:
      final ahora = now ?? DateTime.now();
      final hoy = DateTime(ahora.year, ahora.month, ahora.day);
      return booking.classDate.isBefore(hoy)
          ? HistorialEstado.sinResolver
          : HistorialEstado.agendada;
  }
}

/// Normaliza una hora a "HH:mm" (24 h). Acepta "7:00", "07:00" y "7:00 PM";
/// si no la reconoce, devuelve el texto original.
String horaHHmm(String hora) {
  final m = RegExp(
    r'^\s*(\d{1,2}):(\d{2})\s*([AaPp])?\.?[Mm]?\.?\s*$',
  ).firstMatch(hora);
  if (m == null) return hora;
  var h = int.parse(m.group(1)!);
  final min = m.group(2)!;
  final sufijo = m.group(3)?.toLowerCase();
  if (sufijo == 'p' && h < 12) h += 12;
  if (sufijo == 'a' && h == 12) h = 0;
  if (h > 23) return hora;
  return '${h.toString().padLeft(2, '0')}:$min';
}

/// Reservas de la más reciente a la más antigua (fecha de clase y luego
/// hora). No muta la lista original.
List<Booking> ordenarReservasHistorial(Iterable<Booking> bookings) {
  final lista = bookings.toList();
  lista.sort((a, b) {
    final porFecha = b.classDate.compareTo(a.classDate);
    if (porFecha != 0) return porFecha;
    return horaHHmm(b.scheduleTime).compareTo(horaHHmm(a.scheduleTime));
  });
  return lista;
}

/// Cifras del encabezado del historial.
class HistorialResumen {
  final int total;
  final int asistidas;

  /// No asistió + rechazadas (igual que antes del rediseño).
  final int noAsistidas;
  final int pendientes;
  final MuayThaiRank rango;

  /// Avance dentro de la división actual, 0..1.
  final double progreso;

  const HistorialResumen({
    required this.total,
    required this.asistidas,
    required this.noAsistidas,
    required this.pendientes,
    required this.rango,
    required this.progreso,
  });

  /// Clases que cuentan para el rango (solo las asistidas).
  int get clasesValidas => asistidas;
}

HistorialResumen resumirHistorial(List<Booking> bookings) {
  final asistidas = bookings
      .where((b) => b.status == BookingStatus.attended)
      .length;
  final noAsistidas = bookings
      .where(
        (b) =>
            b.status == BookingStatus.noShow ||
            b.status == BookingStatus.rejected,
      )
      .length;
  final pendientes = bookings
      .where((b) => b.status == BookingStatus.pendingApproval)
      .length;
  final rango = RankingService.rangoDesdeClases(asistidas);
  final progreso =
      RankingService.progresoEnDivision(asistidas) /
      RankingService.clasesPorDivision;

  return HistorialResumen(
    total: bookings.length,
    asistidas: asistidas,
    noAsistidas: noAsistidas,
    pendientes: pendientes,
    rango: rango,
    progreso: progreso.clamp(0.0, 1.0),
  );
}

/// Reservas de un mismo mes ("Diciembre 2026").
class HistorialMes {
  final int year;
  final int month;
  final List<Booking> reservas;

  const HistorialMes({
    required this.year,
    required this.month,
    required this.reservas,
  });

  String get titulo => tituloMesHistorial(year, month);
}

/// "Diciembre 2026".
String tituloMesHistorial(int year, int month) {
  final nombre = dashMonthsLong[month - 1];
  return '${nombre[0].toUpperCase()}${nombre.substring(1)} $year';
}

/// Agrupa por mes de la clase, el mes más reciente primero. Dentro de cada
/// mes conserva el orden recibido.
List<HistorialMes> agruparReservasPorMes(Iterable<Booking> bookings) {
  final grupos = <int, List<Booking>>{};
  for (final b in bookings) {
    final clave = b.classDate.year * 100 + b.classDate.month;
    grupos.putIfAbsent(clave, () => []).add(b);
  }
  final claves = grupos.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final clave in claves)
      HistorialMes(
        year: clave ~/ 100,
        month: clave % 100,
        reservas: grupos[clave]!,
      ),
  ];
}
