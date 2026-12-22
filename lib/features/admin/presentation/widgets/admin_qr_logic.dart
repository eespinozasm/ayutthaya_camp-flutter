import 'package:ayutthaya_camp/core/services/chilean_holidays.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

/// Contenido del QR del gimnasio. Es ESTÁTICO y permanente: el lector de
/// check-in del alumno valida `type == 'gym_checkin'`, así que no debe cambiar.
const adminQrPayload = '{"type":"gym_checkin","gym":"Ayutthaya Camp"}';

/// Clases que se dictan en [hoy], ordenadas por hora. Los feriados de lunes a
/// viernes usan el horario del sábado (misma regla que el agendamiento).
List<ClassSchedule> adminQrClasesDeHoy(
  Iterable<ClassSchedule> horarios,
  DateTime hoy,
) {
  final dia = ChileanHolidays.effectiveDayOfWeek(hoy);
  final clases = horarios.where((s) => s.isOnDay(dia)).toList();
  clases.sort((a, b) => a.time.compareTo(b.time));
  return clases;
}

/// "lunes 21/12". No depende de `initializeDateFormatting`, así la pantalla
/// funciona aunque se abra sin haber inicializado el locale.
String adminQrFechaCorta(DateTime fecha) {
  final dia = dashWeekdaysLong[fecha.weekday - 1].toLowerCase();
  final d = fecha.day.toString().padLeft(2, '0');
  final m = fecha.month.toString().padLeft(2, '0');
  return '$dia $d/$m';
}
