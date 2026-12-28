import 'package:flutter/material.dart';

import '../../../../core/services/attendance_window.dart';
import '../../../../core/services/chilean_holidays.dart';
import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../bookings/models/booking.dart';
import '../../../schedules/models/class_schedule.dart';

/// Lógica pura (sin Flutter widgets ni Firestore) de la pantalla Agendar
/// clase: agrupación por franja, cupos, duración, días de la tira semanal y
/// estados del botón de reserva. Va separada para poder probarla sola.

// ---------------------------------------------------------------------------
// Franjas horarias
// ---------------------------------------------------------------------------

enum FranjaClase { manana, tarde, noche }

String etiquetaFranja(FranjaClase f) => switch (f) {
  FranjaClase.manana => 'Mañana',
  FranjaClase.tarde => 'Tarde',
  FranjaClase.noche => 'Noche',
};

/// Minutos desde medianoche de un "H:mm" / "HH:mm". Un valor ilegible cuenta
/// como 0 para no romper el render por un horario mal cargado.
int minutosDeHora(String hhmm) {
  final p = hhmm.split(':');
  if (p.length != 2) return 0;
  final h = int.tryParse(p[0].trim()) ?? 0;
  final m = int.tryParse(p[1].trim()) ?? 0;
  return h * 60 + m;
}

/// Mañana (antes de 12:00), Tarde (12:00 a 18:59) y Noche (desde 19:00).
FranjaClase franjaDeHora(String hhmm) {
  final min = minutosDeHora(hhmm);
  if (min < 12 * 60) return FranjaClase.manana;
  if (min < 19 * 60) return FranjaClase.tarde;
  return FranjaClase.noche;
}

class GrupoFranja {
  final FranjaClase franja;
  final List<ClassSchedule> clases;

  const GrupoFranja(this.franja, this.clases);
}

/// Agrupa las clases por franja (solo las franjas con clases), ordenadas por
/// hora dentro de cada una. Ante horas iguales respeta el orden de entrada.
List<GrupoFranja> agruparPorFranja(List<ClassSchedule> clases) {
  final indices = List<int>.generate(clases.length, (i) => i)
    ..sort((a, b) {
      final porHora = minutosDeHora(
        clases[a].time,
      ).compareTo(minutosDeHora(clases[b].time));
      return porHora != 0 ? porHora : a.compareTo(b);
    });

  return [
    for (final franja in FranjaClase.values)
      if (indices.any((i) => franjaDeHora(clases[i].time) == franja))
        GrupoFranja(franja, [
          for (final i in indices)
            if (franjaDeHora(clases[i].time) == franja) clases[i],
        ]),
  ];
}

// ---------------------------------------------------------------------------
// Duración
// ---------------------------------------------------------------------------

/// Minutos que dura la clase de [time]: 60 la primera del día, 90 las demás.
int duracionClaseMin(String time, Iterable<String> horariosDelDia) {
  final esPrimera = AttendanceWindow.esPrimeraClaseDelDia(time, horariosDelDia);
  return AttendanceWindow.duracionClase(
    esPrimeraClaseDelDia: esPrimera,
  ).inMinutes;
}

String textoDuracion(int minutos) => '$minutos MIN';

// ---------------------------------------------------------------------------
// Cupos
// ---------------------------------------------------------------------------

enum NivelCupos { ok, ultimos, llena }

/// Con este número de cupos o menos se avisa "¡Últimos N cupos!".
const umbralUltimosCupos = 5;

class CuposInfo {
  final int disponibles;
  final int capacidad;
  final NivelCupos nivel;

  /// "30 cupos", "¡Últimos 3 cupos!" o "Llena".
  final String texto;

  /// Fracción de la capacidad que sigue libre (0 a 1), para la barra.
  final double fraccion;

  const CuposInfo({
    required this.disponibles,
    required this.capacidad,
    required this.nivel,
    required this.texto,
    required this.fraccion,
  });

  bool get llena => nivel == NivelCupos.llena;
}

CuposInfo cuposInfo({required int capacidad, required int inscritos}) {
  final disponibles = capacidad - inscritos;
  final fraccion = capacidad <= 0
      ? 0.0
      : (disponibles / capacidad).clamp(0.0, 1.0);

  if (disponibles <= 0) {
    return CuposInfo(
      disponibles: 0,
      capacidad: capacidad,
      nivel: NivelCupos.llena,
      texto: 'Llena',
      fraccion: 0,
    );
  }
  if (disponibles <= umbralUltimosCupos) {
    return CuposInfo(
      disponibles: disponibles,
      capacidad: capacidad,
      nivel: NivelCupos.ultimos,
      texto: disponibles == 1
          ? '¡Último cupo!'
          : '¡Últimos $disponibles cupos!',
      fraccion: fraccion,
    );
  }
  return CuposInfo(
    disponibles: disponibles,
    capacidad: capacidad,
    nivel: NivelCupos.ok,
    texto: '$disponibles cupos',
    fraccion: fraccion,
  );
}

// ---------------------------------------------------------------------------
// Botón de reserva
// ---------------------------------------------------------------------------

enum AgendarAccion {
  cargando,
  reservar,
  agendada,
  llena,
  finalizada,
  suspendida,
  bloqueada;

  /// Solo se puede tocar para reservar.
  bool get habilitada => this == AgendarAccion.reservar;

  String get etiqueta => switch (this) {
    AgendarAccion.cargando => '',
    AgendarAccion.reservar => 'RESERVAR',
    AgendarAccion.agendada => 'AGENDADA',
    AgendarAccion.llena => 'LLENA',
    AgendarAccion.finalizada => 'FINALIZADA',
    AgendarAccion.suspendida => 'SUSPENDIDA',
    AgendarAccion.bloqueada => 'NO DISPONIBLE',
  };
}

/// Mismo orden de prioridad que el botón anterior: suspendida, finalizada,
/// llena, ya agendada, bloqueada por público y, si nada aplica, reservar.
/// [pasada] ya debe incluir el caso suspendida, igual que `hasPassed` en la
/// tarjeta. [bloqueada]: la clase no es para este alumno (ver
/// `motivoBloqueo`); una reserva ya hecha por el Kru sigue viéndose agendada.
AgendarAccion accionDeClase({
  required bool cargando,
  required bool suspendida,
  required bool pasada,
  required bool llena,
  required bool agendada,
  bool bloqueada = false,
}) {
  if (cargando) return AgendarAccion.cargando;
  if (suspendida) return AgendarAccion.suspendida;
  if (pasada) return AgendarAccion.finalizada;
  if (llena) return AgendarAccion.llena;
  if (agendada) return AgendarAccion.agendada;
  if (bloqueada) return AgendarAccion.bloqueada;
  return AgendarAccion.reservar;
}

// ---------------------------------------------------------------------------
// Plan del alumno
// ---------------------------------------------------------------------------

/// Fracción de clases del mes ya usadas (0 a 1). Un límite no positivo cuenta
/// como agotado.
double fraccionPlan(int usadas, int limite) {
  if (limite <= 0) return 1;
  return (usadas / limite).clamp(0.0, 1.0);
}

String textoPlanLimitado(int usadas, int limite) => '$usadas de $limite clases';

// ---------------------------------------------------------------------------
// Fechas, tira semanal y mes
// ---------------------------------------------------------------------------

/// Fecha sin hora (hora local).
DateTime soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

bool mismoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Lunes de la semana de [d].
DateTime lunesDeSemana(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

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

/// "DIC 2026".
String mesAnioCorto(DateTime d) => '${_mesesCortos[d.month - 1]} ${d.year}';

/// "DICIEMBRE 2026".
String mesAnioLargo(DateTime d) =>
    '${dashMonthsLong[d.month - 1].toUpperCase()} ${d.year}';

/// ¿Está [d] dentro del rango seleccionable [hoy]..[ultimoDia]?
bool enRangoAgendable(DateTime d, DateTime hoy, DateTime ultimoDia) =>
    !soloFecha(d).isBefore(soloFecha(hoy)) &&
    !soloFecha(d).isAfter(soloFecha(ultimoDia));

/// Día elegible más cercano a [d] dentro del rango.
DateTime acotarAlRango(DateTime d, DateTime hoy, DateTime ultimoDia) {
  final f = soloFecha(d);
  if (f.isBefore(soloFecha(hoy))) return soloFecha(hoy);
  if (f.isAfter(soloFecha(ultimoDia))) return soloFecha(ultimoDia);
  return f;
}

/// Día a seleccionar al deslizar a la semana anterior (-1) o siguiente (+1),
/// conservando el día de la semana. Devuelve null si esa semana queda fuera
/// del rango (antes de hoy o después del último día agendable).
DateTime? semanaAdyacente(
  DateTime seleccionado,
  int direccion, {
  required DateTime hoy,
  required DateTime ultimoDia,
}) {
  final sel = soloFecha(seleccionado);
  final objetivo = DateTime(sel.year, sel.month, sel.day + 7 * direccion);
  if (direccion < 0) {
    if (!lunesDeSemana(sel).isAfter(lunesDeSemana(hoy))) return null;
    return acotarAlRango(objetivo, hoy, ultimoDia);
  }
  if (lunesDeSemana(objetivo).isAfter(soloFecha(ultimoDia))) return null;
  return acotarAlRango(objetivo, hoy, ultimoDia);
}

/// ¿Hay clases ese día? Los feriados de lunes a viernes usan el horario del
/// sábado, igual que al listar las clases.
bool hayClasesEn(List<ClassSchedule> horarios, DateTime dia) {
  final diaSemana = ChileanHolidays.effectiveDayOfWeek(dia);
  return horarios.any((s) => s.isOnDay(diaSemana));
}

/// Días (sin hora) en que el alumno tiene clase: reservas agendadas, en
/// espera de aprobación o ya asistidas. Las canceladas, rechazadas y las no
/// asistidas no cuentan.
Set<DateTime> diasConReserva(Iterable<Booking> reservas) {
  return {
    for (final b in reservas)
      if (b.status == BookingStatus.confirmed ||
          b.status == BookingStatus.pendingApproval ||
          b.status == BookingStatus.attended)
        soloFecha(b.classDate),
  };
}

/// Gris = hay clases ese día.
final Color agendarPuntoClases = Colors.white.withValues(alpha: 0.28);

/// Ámbar = el alumno ya tiene clase ese día.
const Color agendarPuntoReserva = DashColors.amber;

/// Los 7 días (lunes a domingo) de la semana de [seleccionado] para la tira.
///
/// [horarios] en null significa "aún cargando": no se atenúa ningún día por
/// falta de clases ni se muestran puntos grises. Los días fuera del rango
/// agendable siempre salen atenuados.
List<DashDay> diasDeSemana({
  required DateTime seleccionado,
  required DateTime hoy,
  required DateTime ultimoDia,
  List<ClassSchedule>? horarios,
  Set<DateTime> diasReservados = const {},
}) {
  final lunes = lunesDeSemana(seleccionado);
  final hoyFecha = soloFecha(hoy);

  return List.generate(7, (i) {
    final dia = DateTime(lunes.year, lunes.month, lunes.day + i);
    final enRango = enRangoAgendable(dia, hoy, ultimoDia);
    final conClases = horarios != null && hayClasesEn(horarios, dia);
    final reservado = diasReservados.contains(dia);

    return DashDay(
      date: dia,
      label: mismoDia(dia, hoyFecha) ? 'HOY' : dashWeekdayShort[i],
      selected: mismoDia(dia, seleccionado),
      today: mismoDia(dia, hoyFecha),
      disabled: !enRango || (horarios != null && !conClases),
      dots: [
        if (enRango && conClases) agendarPuntoClases,
        if (reservado) agendarPuntoReserva,
      ],
    );
  });
}

// ---------------------------------------------------------------------------
// Instructor
// ---------------------------------------------------------------------------

/// Iniciales para el avatar: "Francisco Poveda" -> "FP", "Felipe" -> "FE".
String iniciales(String nombre) {
  final partes = nombre
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (partes.isEmpty) return '?';
  if (partes.length == 1) {
    final p = partes.first;
    return p.substring(0, p.length < 2 ? p.length : 2).toUpperCase();
  }
  return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
}
