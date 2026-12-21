import '../../../core/services/attendance_window.dart';
import '../../bookings/models/booking.dart';

/// Reservas de hoy que importan en el inicio: agendadas, o ya confirmadas
/// por el alumno (esperando aprobación). Ordenadas por hora.
List<Booking> reservasDeHoy(List<Booking> todas, DateTime now) {
  final hoy = todas
      .where(
        (b) =>
            _mismoDia(b.classDate, now) &&
            (b.status == BookingStatus.confirmed || b.userConfirmedAttendance),
      )
      .toList();
  hoy.sort((a, b) => a.scheduleTime.compareTo(b.scheduleTime));
  return hoy;
}

/// Qué mostrar como clase destacada y qué quedó de hoy en la lista.
class AgendaDeHoy {
  /// Primera clase de hoy cuya ventana de confirmación aún no se cierra.
  final Booking? destacada;

  /// Resto de las reservas de hoy (ya terminadas o posteriores a la destacada).
  final List<Booking> resto;

  const AgendaDeHoy({this.destacada, this.resto = const []});
}

AgendaDeHoy agendaDeHoy(
  List<Booking> todas,
  DateTime now, {
  List<String> horariosHoy = const [],
}) {
  final hoy = reservasDeHoy(todas, now);
  Booking? destacada;
  for (final b in hoy) {
    final esPrimera = AttendanceWindow.esPrimeraClaseDelDia(
      b.scheduleTime,
      horariosHoy,
    );
    final cerrada = AttendanceWindow.isClosed(
      b.classStartDateTime,
      esPrimeraClaseDelDia: esPrimera,
      now: now,
    );
    if (!cerrada) {
      destacada = b;
      break;
    }
  }
  return AgendaDeHoy(
    destacada: destacada,
    resto: hoy.where((b) => b != destacada).toList(),
  );
}

/// Próxima clase agendada en un día posterior a hoy.
Booking? proximaClase(List<Booking> todas, DateTime now) {
  final inicioHoy = DateTime(now.year, now.month, now.day);
  final futuras = todas
      .where(
        (b) =>
            b.classDate.isAfter(inicioHoy) &&
            (b.status == BookingStatus.confirmed ||
                b.status == BookingStatus.pendingApproval),
      )
      .toList();
  if (futuras.isEmpty) return null;
  futuras.sort((a, b) => a.classStartDateTime.compareTo(b.classStartDateTime));
  return futuras.first;
}

enum EstadoDia { ninguno, agendada, asistida, perdida }

class DiaSemana {
  final DateTime fecha;
  final String letra;
  final EstadoDia estado;
  final bool esHoy;

  const DiaSemana({
    required this.fecha,
    required this.letra,
    required this.estado,
    required this.esHoy,
  });
}

const _letrasDia = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

/// Los 7 días de la semana en curso (lunes a domingo) con su estado.
/// Prioridad por día: asistida > agendada > perdida.
List<DiaSemana> semanaActual(
  List<Booking> todas,
  DateTime now, {
  List<String> horariosHoy = const [],
}) {
  final hoy = DateTime(now.year, now.month, now.day);
  final lunes = DateTime(hoy.year, hoy.month, hoy.day - (hoy.weekday - 1));

  return List.generate(7, (i) {
    final dia = DateTime(lunes.year, lunes.month, lunes.day + i);
    final esHoy = _mismoDia(dia, hoy);
    final esPasado = dia.isBefore(hoy);
    var estado = EstadoDia.ninguno;

    for (final b in todas.where((b) => _mismoDia(b.classDate, dia))) {
      final candidato = _estadoDeReserva(
        b,
        now,
        esHoy: esHoy,
        esPasado: esPasado,
        horariosHoy: horariosHoy,
      );
      if (candidato != null && _gana(candidato, estado)) {
        estado = candidato;
      }
    }
    return DiaSemana(
      fecha: dia,
      letra: _letrasDia[i],
      estado: estado,
      esHoy: esHoy,
    );
  });
}

EstadoDia? _estadoDeReserva(
  Booking b,
  DateTime now, {
  required bool esHoy,
  required bool esPasado,
  required List<String> horariosHoy,
}) {
  switch (b.status) {
    case BookingStatus.attended:
      return EstadoDia.asistida;
    case BookingStatus.pendingApproval:
      return EstadoDia.agendada;
    case BookingStatus.noShow:
    case BookingStatus.rejected:
      return EstadoDia.perdida;
    case BookingStatus.cancelled:
      return null;
    case BookingStatus.confirmed:
      if (b.userConfirmedAttendance) return EstadoDia.agendada;
      if (esPasado) return EstadoDia.perdida;
      if (esHoy) {
        final esPrimera = AttendanceWindow.esPrimeraClaseDelDia(
          b.scheduleTime,
          horariosHoy,
        );
        final cerrada = AttendanceWindow.isClosed(
          b.classStartDateTime,
          esPrimeraClaseDelDia: esPrimera,
          now: now,
        );
        return cerrada ? EstadoDia.perdida : EstadoDia.agendada;
      }
      return EstadoDia.agendada;
  }
}

bool _gana(EstadoDia nuevo, EstadoDia actual) {
  int peso(EstadoDia e) => switch (e) {
    EstadoDia.asistida => 3,
    EstadoDia.agendada => 2,
    EstadoDia.perdida => 1,
    EstadoDia.ninguno => 0,
  };
  return peso(nuevo) > peso(actual);
}

bool _mismoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

const _diasCortos = ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'];
const _mesesCortos = [
  'ENE',
  'FEB',
  'MAR',
  'ABR',
  'MAY',
  'JUN',
  'JUL',
  'AGO',
  'SEP',
  'OCT',
  'NOV',
  'DIC',
];

/// "MAÑANA" o "VIE 26 DIC".
String etiquetaFecha(DateTime fecha, DateTime now) {
  final hoy = DateTime(now.year, now.month, now.day);
  final manana = DateTime(hoy.year, hoy.month, hoy.day + 1);
  if (_mismoDia(fecha, manana)) return 'MAÑANA';
  return '${_diasCortos[fecha.weekday - 1]} ${fecha.day} '
      '${_mesesCortos[fecha.month - 1]}';
}

/// "1 H 24 MIN", "35 MIN" o "AHORA" si ya comenzó.
String cuentaRegresiva(Duration falta) {
  if (falta.inSeconds <= 0) return 'AHORA';
  final totalMin = (falta.inSeconds / 60).ceil();
  final h = totalMin ~/ 60;
  final m = totalMin % 60;
  if (h == 0) return '$m MIN';
  if (m == 0) return '$h H';
  return '$h H $m MIN';
}

/// Normaliza "7:00" a "07:00" para mostrarlo.
String horaCorta(String hhmm) {
  final p = hhmm.split(':');
  if (p.length != 2) return hhmm;
  return '${p[0].padLeft(2, '0')}:${p[1].padLeft(2, '0')}';
}
