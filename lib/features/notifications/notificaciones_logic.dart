import '../../core/ui/dash_components.dart';
import '../bookings/models/booking.dart';
import '../dashboard/domain/dashboard_logic.dart' show horaCorta;

/// Lógica pura de la campana de notificaciones (admin y alumno).

/// Quien nunca abrió la campana solo ve como nuevo lo de este período, para
/// no estrenarla con un contador inflado por el historial.
const ventanaInicialNotificaciones = Duration(days: 7);

/// ¿[fecha] es posterior a la última vez que se abrió la campana ([visto])?
bool esNotificacionNueva(DateTime? fecha, DateTime? visto, DateTime now) {
  if (fecha == null) return false;
  return fecha.isAfter(visto ?? now.subtract(ventanaInicialNotificaciones));
}

int contarNotificacionesNuevas(
  Iterable<DateTime?> fechas,
  DateTime? visto,
  DateTime now,
) => fechas.where((f) => esNotificacionNueva(f, visto, now)).length;

/// Hasta cuándo queda todo visto al abrir la campana. Los avisos traen la hora
/// del servidor: si el reloj del teléfono va atrasado, manda el más reciente.
DateTime marcaDeVisto(Iterable<DateTime?> fechas, DateTime now) {
  var marca = now;
  for (final f in fechas) {
    if (f != null && f.isAfter(marca)) marca = f;
  }
  return marca;
}

/// Inscripciones que le corresponden a un admin, la más reciente primero. Con
/// [soloInstructor] se limita a las clases de ese instructor (admins con
/// `classVisibility: own`), la misma regla que usan las push del servidor.
List<Booking> inscripcionesPara(
  Iterable<Booking> reservas, {
  String? soloInstructor,
}) {
  final lista = reservas
      // Las que agregó un admin al pasar lista no son inscripciones.
      .where((b) => b.addedBy == null)
      .where((b) => soloInstructor == null || b.instructor == soloInstructor)
      .toList();
  lista.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return lista;
}

int _diasDeCalendario(DateTime fecha, DateTime now) => DateTime.utc(
  now.year,
  now.month,
  now.day,
).difference(DateTime.utc(fecha.year, fecha.month, fecha.day)).inDays;

/// "ahora", "hace 5 min", "hace 3 h", "ayer", "hace 4 días" o "18/12/2026".
String haceCuanto(DateTime fecha, DateTime now) {
  final d = now.difference(fecha);
  if (d.inMinutes < 1) return 'ahora';
  if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
  if (d.inHours < 24) return 'hace ${d.inHours} h';
  final dias = _diasDeCalendario(fecha, now);
  if (dias <= 1) return 'ayer';
  if (dias < 7) return 'hace $dias días';
  final dd = fecha.day.toString().padLeft(2, '0');
  final mm = fecha.month.toString().padLeft(2, '0');
  return '$dd/$mm/${fecha.year}';
}

/// Título del grupo: "Hoy", "Ayer" o "Lunes 14 de diciembre".
String etiquetaDiaNotificacion(DateTime fecha, DateTime now) {
  final dias = _diasDeCalendario(fecha, now);
  if (dias <= 0) return 'Hoy';
  if (dias == 1) return 'Ayer';
  return dashFechaLarga(fecha);
}

/// "Muay Thai · mar 22 dic · 19:00".
String detalleClaseInscripcion(Booking b) {
  final dia = dashWeekdayShort[b.classDate.weekday - 1].toLowerCase();
  final mes = dashMonthsLong[b.classDate.month - 1].substring(0, 3);
  return '${b.scheduleType} · $dia ${b.classDate.day} $mes · '
      '${horaCorta(b.scheduleTime)}';
}
