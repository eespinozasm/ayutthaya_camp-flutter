import '../../../../core/services/attendance_window.dart';
import '../../../../core/ui/dash_components.dart';
import '../../../bookings/models/booking.dart';

/// Lógica pura de la pantalla Mis Clases (sin Flutter ni Firebase): qué
/// reservas va en cada pestaña, cómo se agrupan, qué estado muestran y qué
/// acciones se ofrecen. La pantalla solo la consume.

enum MisClasesTab { proximas, completadas, canceladas }

const misClasesTabLabels = ['Próximas', 'Completadas', 'Canceladas'];

DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

bool _mismoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// ¿La reserva va en la pestaña [tab]? Misma regla de siempre:
/// - Próximas: agendadas de hoy o futuras, y las confirmaciones de hoy que
///   esperan aprobación.
/// - Completadas: asistió, no asistió, rechazadas y confirmaciones pendientes
///   de días anteriores.
/// - Canceladas: las canceladas.
bool perteneceATab(Booking b, MisClasesTab tab, DateTime now) {
  final hoy = _soloFecha(now);
  final esHoy = _mismoDia(b.classDate, hoy);
  final esFutura = b.classDate.isAfter(hoy);
  switch (tab) {
    case MisClasesTab.proximas:
      return (b.status == BookingStatus.confirmed && (esFutura || esHoy)) ||
          (b.status == BookingStatus.pendingApproval && esHoy);
    case MisClasesTab.completadas:
      return b.status == BookingStatus.attended ||
          b.status == BookingStatus.noShow ||
          b.status == BookingStatus.rejected ||
          (b.status == BookingStatus.pendingApproval && !esHoy);
    case MisClasesTab.canceladas:
      return b.status == BookingStatus.cancelled;
  }
}

DateTime _inicio(Booking b) {
  try {
    return b.classStartDateTime;
  } catch (_) {
    // Hora mal formada: se ordena por el día.
    return b.classDate;
  }
}

/// Reservas de la pestaña. Las próximas van en orden cronológico; el historial
/// (completadas y canceladas), de la más reciente a la más antigua.
List<Booking> reservasDeTab(
  List<Booking> todas,
  MisClasesTab tab,
  DateTime now,
) {
  final filtradas = todas.where((b) => perteneceATab(b, tab, now)).toList();
  filtradas.sort(
    (a, b) => tab == MisClasesTab.proximas
        ? _inicio(a).compareTo(_inicio(b))
        : _inicio(b).compareTo(_inicio(a)),
  );
  return filtradas;
}

/// "2 próximas" / "1 próxima".
String subtituloProximas(int n) => n == 1 ? '1 próxima' : '$n próximas';

// ---------------------------------------------------------------------------
// Agrupación por día
// ---------------------------------------------------------------------------

class GrupoReservas {
  final DateTime fecha;

  /// "Hoy", "Mañana", "Jueves 24"...
  final String etiqueta;
  final List<Booking> reservas;

  const GrupoReservas({
    required this.fecha,
    required this.etiqueta,
    required this.reservas,
  });
}

/// "Hoy", "Mañana" o la fecha. En el mes en curso basta "Jueves 24" (el bloque
/// de fecha de la tarjeta ya muestra el mes); fuera de él se agrega el mes
/// ("Jueves 7 de enero") y, si es de otro año, también el año.
String etiquetaGrupo(DateTime fecha, DateTime now) {
  final hoy = _soloFecha(now);
  final manana = DateTime(hoy.year, hoy.month, hoy.day + 1);
  if (_mismoDia(fecha, hoy)) return 'Hoy';
  if (_mismoDia(fecha, manana)) return 'Mañana';
  if (fecha.year == now.year && fecha.month == now.month) {
    return '${dashWeekdaysLong[fecha.weekday - 1]} ${fecha.day}';
  }
  final base = dashFechaLarga(fecha);
  return fecha.year == now.year ? base : '$base ${fecha.year}';
}

/// Agrupa reservas ya ordenadas por día, conservando el orden.
List<GrupoReservas> agruparPorDia(List<Booking> ordenadas, DateTime now) {
  final grupos = <GrupoReservas>[];
  for (final b in ordenadas) {
    final dia = _soloFecha(b.classDate);
    if (grupos.isNotEmpty && _mismoDia(grupos.last.fecha, dia)) {
      grupos.last.reservas.add(b);
    } else {
      grupos.add(
        GrupoReservas(
          fecha: dia,
          etiqueta: etiquetaGrupo(dia, now),
          reservas: [b],
        ),
      );
    }
  }
  return grupos;
}

// ---------------------------------------------------------------------------
// Bloque de fecha
// ---------------------------------------------------------------------------

/// "LUN".
String diaSemanaCorto(DateTime d) => dashWeekdayShort[d.weekday - 1];

/// "DIC".
String mesCortoMayus(DateTime d) =>
    dashMonthsLong[d.month - 1].substring(0, 3).toUpperCase();

// ---------------------------------------------------------------------------
// Estado único de la tarjeta
// ---------------------------------------------------------------------------

enum EstadoReserva {
  agendada,
  confirmada,
  noConfirmada,
  asistio,
  noAsistio,
  cancelada,
  porAprobar,
  rechazada,
}

String textoEstado(EstadoReserva e) => switch (e) {
  EstadoReserva.agendada => 'Agendada',
  EstadoReserva.confirmada => 'Confirmada',
  EstadoReserva.noConfirmada => 'No confirmada',
  EstadoReserva.asistio => 'Asistió',
  EstadoReserva.noAsistio => 'No asistió',
  EstadoReserva.cancelada => 'Cancelada',
  EstadoReserva.porAprobar => 'Por aprobar',
  EstadoReserva.rechazada => 'Rechazada',
};

/// Estado que resume la tarjeta en un solo chip. Una reserva agendada se
/// afina con lo que antes mostraba la caja de confirmación: ya confirmada por
/// el alumno ("Confirmada") o con la ventana cerrada sin confirmar ("No
/// confirmada").
EstadoReserva estadoDeReserva(
  Booking b, {
  required DateTime now,
  List<String> horariosDia = const [],
}) {
  switch (b.status) {
    case BookingStatus.attended:
      return EstadoReserva.asistio;
    case BookingStatus.noShow:
      return EstadoReserva.noAsistio;
    case BookingStatus.cancelled:
      return EstadoReserva.cancelada;
    case BookingStatus.pendingApproval:
      return EstadoReserva.porAprobar;
    case BookingStatus.rejected:
      return EstadoReserva.rechazada;
    case BookingStatus.confirmed:
      if (b.userConfirmedAttendance) return EstadoReserva.confirmada;
      final esPrimera = AttendanceWindow.esPrimeraClaseDelDia(
        b.scheduleTime,
        horariosDia,
      );
      final cerrada = AttendanceWindow.isClosed(
        b.classStartDateTime,
        esPrimeraClaseDelDia: esPrimera,
        now: now,
      );
      return cerrada ? EstadoReserva.noConfirmada : EstadoReserva.agendada;
  }
}

// ---------------------------------------------------------------------------
// Acciones
// ---------------------------------------------------------------------------

enum AccionConfirmar { oculta, habilitada, bloqueada }

enum AccionCancelar { oculta, habilitada, noDisponible }

class AccionesReserva {
  final AccionConfirmar confirmar;

  /// Hora desde la que se puede confirmar ("18:45"); solo con [confirmar]
  /// bloqueada.
  final String? disponibleDesde;
  final AccionCancelar cancelar;

  /// Horas que faltan para la clase (truncadas, como en los mensajes).
  final int horasParaClase;

  const AccionesReserva({
    required this.confirmar,
    required this.disponibleDesde,
    required this.cancelar,
    required this.horasParaClase,
  });
}

/// Regla de cancelación: al menos 24 horas de anticipación.
const horasMinimasParaCancelar = 24;

String _hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Qué acciones se ofrecen para una reserva:
/// - Confirmar asistencia: habilitada dentro de la ventana (15 min antes del
///   inicio hasta 15 min después del término); bloqueada con candado si la
///   clase es hoy y la ventana aún no abre.
/// - Cancelar: solo para reservas agendadas de días posteriores; deshabilitada
///   con menos de 24 h. En una clase de hoy que aún no empieza solo se avisa
///   que la cancelación no está disponible.
AccionesReserva accionesDeReserva(
  Booking b, {
  required DateTime now,
  List<String> horariosDia = const [],
}) {
  final inicio = b.classStartDateTime;
  final horas = inicio.difference(now).inHours;
  final hoy = _soloFecha(now);
  final esHoy = _mismoDia(b.classDate, hoy);
  final esFutura = b.classDate.isAfter(hoy);
  final esPrimera = AttendanceWindow.esPrimeraClaseDelDia(
    b.scheduleTime,
    horariosDia,
  );

  var confirmar = AccionConfirmar.oculta;
  String? disponibleDesde;
  if (b.status == BookingStatus.confirmed && !b.userConfirmedAttendance) {
    final abierta = AttendanceWindow.isOpen(
      inicio,
      esPrimeraClaseDelDia: esPrimera,
      now: now,
    );
    final cerrada = AttendanceWindow.isClosed(
      inicio,
      esPrimeraClaseDelDia: esPrimera,
      now: now,
    );
    if (abierta) {
      confirmar = AccionConfirmar.habilitada;
    } else if (esHoy && !cerrada) {
      confirmar = AccionConfirmar.bloqueada;
      disponibleDesde = _hhmm(AttendanceWindow.opensAt(inicio));
    }
  }

  var cancelar = AccionCancelar.oculta;
  if (b.status == BookingStatus.confirmed) {
    if (esFutura) {
      cancelar = horas >= horasMinimasParaCancelar
          ? AccionCancelar.habilitada
          : AccionCancelar.noDisponible;
    } else if (esHoy && !b.userConfirmedAttendance && inicio.isAfter(now)) {
      cancelar = AccionCancelar.noDisponible;
    }
  }

  return AccionesReserva(
    confirmar: confirmar,
    disponibleDesde: disponibleDesde,
    cancelar: cancelar,
    horasParaClase: horas,
  );
}

// ---------------------------------------------------------------------------
// Textos
// ---------------------------------------------------------------------------

/// "7:00 PM" (formato de los mensajes de cancelación).
String hora12(String time24) {
  final parts = time24.split(':');
  final hour = int.parse(parts[0]);
  final minute = parts[1];

  if (hour < 12) {
    return hour == 0 ? '12:$minute AM' : '$hour:$minute AM';
  } else if (hour == 12) {
    return '12:$minute PM';
  } else {
    return '${hour - 12}:$minute PM';
  }
}

String textoDisponibleDesde(String hhmm) => 'Disponible desde las $hhmm';

const textoCancelacionNoDisponible =
    'Cancelación no disponible (menos de 24 h)';

/// Cuerpo de la hoja "No se puede cancelar".
String mensajeCancelacionBloqueada({
  required String fecha,
  required String hora,
  required int horas,
}) =>
    'Para cancelar una clase debes hacerlo con al menos 24 horas de anticipación.\n\n'
    'Tu clase es el $fecha a las $hora.\n\n'
    'Faltan $horas horas para tu clase.';

/// Cuerpo de la hoja de confirmación de cancelación.
String mensajeConfirmarCancelacion({
  required String tipo,
  required String fecha,
  required String hora,
  required int horas,
}) =>
    '¿Estás seguro de cancelar tu clase de $tipo del $fecha a las $hora?\n\n'
    'Faltan $horas horas para tu clase.';

/// Mensaje vacío por pestaña.
String mensajeVacio(MisClasesTab tab) => switch (tab) {
  MisClasesTab.proximas => 'No tienes clases próximas',
  MisClasesTab.canceladas => 'No tienes clases canceladas',
  MisClasesTab.completadas => 'Aún no has completado ninguna clase',
};

/// ¿El error de Firestore pide crear un índice?
bool esErrorDeIndice(Object? error) => error.toString().contains('index');
