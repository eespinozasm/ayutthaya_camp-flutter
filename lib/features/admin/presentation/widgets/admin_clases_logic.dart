import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/services/chilean_holidays.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

/// Lógica pura de la pantalla Gestión de Clases (admin): estado de cada
/// clase, conteos de reservas, resumen del día, armado de la tira semanal y
/// estado visual de cada alumno. Sin Firestore, para testearla en aislamiento.

// ---------------------------------------------------------------------------
// Estado de la clase
// ---------------------------------------------------------------------------

/// Estado visual de una clase en la fecha seleccionada.
enum AdminClaseEstado { completada, enCurso, proxima, suspendida }

extension AdminClaseEstadoX on AdminClaseEstado {
  String get etiqueta => switch (this) {
    AdminClaseEstado.completada => 'COMPLETADA',
    AdminClaseEstado.enCurso => 'EN CURSO',
    AdminClaseEstado.proxima => 'PRÓXIMA',
    AdminClaseEstado.suspendida => 'SUSPENDIDA',
  };
}

bool adminMismoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

({int h, int m})? _parseHora(String hora) {
  final partes = hora.split(':');
  if (partes.length != 2) return null;
  final h = int.tryParse(partes[0].trim());
  final m = int.tryParse(partes[1].trim());
  if (h == null || m == null) return null;
  return (h: h, m: m);
}

/// Hora en 24 h con dos dígitos ("7:00" -> "07:00"). Si no se puede
/// interpretar se devuelve tal cual.
String adminHoraDisplay(String hora) {
  final hm = _parseHora(hora);
  if (hm == null) return hora;
  return '${hm.h.toString().padLeft(2, '0')}:${hm.m.toString().padLeft(2, '0')}';
}

/// Estado de una clase de [hora] ("HH:mm") en [fecha], visto desde [ahora].
///
/// Mismas reglas que `AdminClasesViewModel.getClassStatus`: un día pasado
/// está completo y uno futuro es próximo; hoy, la clase está en curso desde
/// 15 min antes de su inicio hasta 1 h después, y completada tras eso. Una
/// clase suspendida en esa fecha prevalece sobre cualquier otro estado.
AdminClaseEstado adminEstadoDeClase({
  required String hora,
  required DateTime fecha,
  required DateTime ahora,
  bool suspendida = false,
}) {
  if (suspendida) return AdminClaseEstado.suspendida;

  final dia = DateTime(fecha.year, fecha.month, fecha.day);
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  if (dia != hoy) {
    return dia.isBefore(hoy)
        ? AdminClaseEstado.completada
        : AdminClaseEstado.proxima;
  }

  final hm = _parseHora(hora);
  if (hm == null) return AdminClaseEstado.proxima;
  final inicio = DateTime(fecha.year, fecha.month, fecha.day, hm.h, hm.m);
  final fin = inicio.add(const Duration(hours: 1));
  if (!ahora.isBefore(fin)) return AdminClaseEstado.completada;
  if (ahora.isAfter(inicio.subtract(const Duration(minutes: 15)))) {
    return AdminClaseEstado.enCurso;
  }
  return AdminClaseEstado.proxima;
}

// ---------------------------------------------------------------------------
// Resumen del día
// ---------------------------------------------------------------------------

class AdminResumenDia {
  final int completadas;

  /// Clases que se dictan ese día (las suspendidas no cuentan).
  final int total;

  const AdminResumenDia({required this.completadas, required this.total});

  /// "5 de 6 completadas"; vacío si no hay clases activas.
  String get texto {
    if (total == 0) return '';
    return '$completadas de $total completada${total == 1 ? '' : 's'}';
  }
}

AdminResumenDia adminResumenDelDia(
  Iterable<ClassSchedule> schedules, {
  required Set<String> suspendidas,
  required DateTime fecha,
  required DateTime ahora,
}) {
  var completadas = 0;
  var total = 0;
  for (final s in schedules) {
    final estado = adminEstadoDeClase(
      hora: s.time,
      fecha: fecha,
      ahora: ahora,
      suspendida: s.id != null && suspendidas.contains(s.id),
    );
    if (estado == AdminClaseEstado.suspendida) continue;
    total++;
    if (estado == AdminClaseEstado.completada) completadas++;
  }
  return AdminResumenDia(completadas: completadas, total: total);
}

// ---------------------------------------------------------------------------
// Conteos de reservas
// ---------------------------------------------------------------------------

/// Reservas que siguen "vivas" (no canceladas, rechazadas ni inasistidas).
bool adminReservaActiva(BookingStatus status) =>
    status == BookingStatus.confirmed ||
    status == BookingStatus.pendingApproval ||
    status == BookingStatus.attended;

class AdminClaseConteo {
  /// Alumnos con asistencia validada.
  final int asistieron;

  /// Reservas vivas (confirmadas o asistidas).
  final int inscritos;

  /// Todas las reservas del horario en la fecha (incluye canceladas).
  final int totalReservas;

  /// Cupo del horario.
  final int cupo;

  const AdminClaseConteo({
    required this.asistieron,
    required this.inscritos,
    required this.totalReservas,
    required this.cupo,
  });

  /// "asistentes/cupo" (p. ej. "12/30").
  String get texto => '$asistieron/$cupo';

  /// Fracción 0..1 de la barra: asistentes sobre cupo.
  double get avance => cupo <= 0 ? 0 : (asistieron / cupo).clamp(0.0, 1.0);
}

AdminClaseConteo adminContarReservas(
  Iterable<Booking> bookings, {
  required int cupo,
}) {
  var asistieron = 0;
  var inscritos = 0;
  var total = 0;
  for (final b in bookings) {
    total++;
    if (b.status == BookingStatus.attended ||
        b.status == BookingStatus.pendingApproval) {
      asistieron++;
    }
    if (adminReservaActiva(b.status)) inscritos++;
  }
  return AdminClaseConteo(
    asistieron: asistieron,
    inscritos: inscritos,
    totalReservas: total,
    cupo: cupo,
  );
}

// ---------------------------------------------------------------------------
// Tira semanal
// ---------------------------------------------------------------------------

/// Lunes de la semana que contiene [d] (a medianoche).
DateTime adminLunesDeSemana(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Días de la semana (1=lun..7=dom) en que algún horario dicta clases.
Set<int> adminDiasConClases(Iterable<ClassSchedule> schedules) => {
  for (final s in schedules) ...s.daysOfWeek,
};

/// ¿Hay clases en [fecha]? `null` si no se puede saber (horarios aún no
/// cargados). Los feriados lun-vie usan el horario del sábado.
bool? adminDiaConClases(DateTime fecha, Set<int>? diasConClases) {
  if (diasConClases == null) return null;
  return diasConClases.contains(ChileanHolidays.effectiveDayOfWeek(fecha));
}

const _puntoDiaConClases = Color(0x47FFFFFF);

/// Los 7 días (lunes a domingo) de la semana de [seleccionada]. Hoy lleva la
/// etiqueta "HOY"; los días sin clases (si se conocen) salen atenuados y sin
/// punto.
List<DashDay> adminArmarDiasTira({
  required DateTime seleccionada,
  required DateTime hoy,
  Set<int>? diasConClases,
}) {
  final lunes = adminLunesDeSemana(seleccionada);
  return [
    for (var i = 0; i < 7; i++)
      () {
        final fecha = DateTime(lunes.year, lunes.month, lunes.day + i);
        final esHoy = adminMismoDia(fecha, hoy);
        final conClases = adminDiaConClases(fecha, diasConClases);
        return DashDay(
          date: fecha,
          label: esHoy ? 'HOY' : dashWeekdayShort[i],
          selected: adminMismoDia(fecha, seleccionada),
          today: esHoy,
          disabled: conClases == false,
          dots: conClases == false ? const [] : const [_puntoDiaConClases],
        );
      }(),
  ];
}

// ---------------------------------------------------------------------------
// Alumnos de una clase
// ---------------------------------------------------------------------------

/// Cómo se presenta la reserva de un alumno en la lista.
class AdminAlumnoEstado {
  /// Color de acento de la fila (null = neutra).
  final Color? acento;

  /// Texto bajo el nombre.
  final String detalle;
  final Color colorDetalle;

  /// Marca vigente: true asistió, false no asistió, null sin marcar.
  final bool? asistio;

  const AdminAlumnoEstado({
    this.acento,
    required this.detalle,
    required this.colorDetalle,
    this.asistio,
  });
}

/// "Asistió" y cómo se registró, para que el Kru distinga lo verificado.
String _detalleAsistio(Booking b) => switch (b.attendedVia) {
  AttendedVia.app => 'Asistió · confirmó en la app',
  AttendedVia.qr => 'Asistió · escaneó el QR',
  AttendedVia.admin => 'Asistió · marcado por el Kru',
  _ => 'Asistió',
};

AdminAlumnoEstado adminEstadoDeReserva(Booking b) {
  switch (b.status) {
    case BookingStatus.attended:
    case BookingStatus.pendingApproval:
      return AdminAlumnoEstado(
        acento: DashColors.green,
        detalle: _detalleAsistio(b),
        colorDetalle: DashColors.green,
        asistio: true,
      );
    case BookingStatus.rejected:
    case BookingStatus.noShow:
      return const AdminAlumnoEstado(
        acento: DashColors.red,
        detalle: 'No asistió',
        colorDetalle: DashColors.red,
        asistio: false,
      );
    case BookingStatus.cancelled:
      return const AdminAlumnoEstado(
        acento: Colors.grey,
        detalle: 'Canceló',
        colorDetalle: Colors.grey,
      );
    case BookingStatus.confirmed:
      return const AdminAlumnoEstado(
        detalle: 'Sin confirmar',
        colorDetalle: DashColors.orange,
      );
  }
}

/// ¿Hay reservas sin decisión para ofrecer "Confirmar todos"?
bool adminHayPendientesDeDecision(Iterable<Booking> bookings) =>
    bookings.any((b) => b.status == BookingStatus.confirmed);

/// Iniciales para el avatar ("Diego Merino" -> "DM", "Madonna" -> "M").
String adminIniciales(String nombre) {
  final partes = nombre
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (partes.isEmpty) return '?';
  if (partes.length == 1) return partes.first.substring(0, 1).toUpperCase();
  return (partes[0].substring(0, 1) + partes[1].substring(0, 1)).toUpperCase();
}

const adminAvatarColores = [
  Color(0xFF3B82F6),
  Color(0xFFA855F7),
  Color(0xFFEC4899),
  Color(0xFF14B8A6),
  Color(0xFFF59E0B),
  Color(0xFF6366F1),
  Color(0xFFEF4444),
];

/// Color estable por nombre (mismo alumno, mismo color en cada pantalla).
Color adminColorAvatar(String nombre) {
  var h = 0;
  for (final u in nombre.codeUnits) {
    h = (h * 31 + u) & 0x7fffffff;
  }
  return adminAvatarColores[h % adminAvatarColores.length];
}
