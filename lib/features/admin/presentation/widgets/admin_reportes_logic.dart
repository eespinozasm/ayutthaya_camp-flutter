import 'dart:math' as math;

import '../../../../core/ui/dash_components.dart';

/// Lógica pura de la pantalla de Reportes: normalización de tipos, formatos,
/// porcentajes, alturas de barras y modelos tipados de los tres reportes.
///
/// Los mapas que devuelve `AdminReportesViewModel` son dinámicos; todo lo que
/// la UI lee pasa primero por estos modelos para que un tipo inesperado
/// (double en vez de int, null, lista vacía...) o una división por cero NUNCA
/// termine como una excepción dentro de un `build` (en release eso se ve como
/// un recuadro gris a pantalla completa).

// ---------------------------------------------------------------------------
// Normalización de tipos
// ---------------------------------------------------------------------------

/// Convierte de forma segura cualquier valor numérico (`int`, `double`,
/// `num`, `String`) a `int`. NaN, infinito, null o basura devuelven
/// [fallback]; los decimales se redondean.
int reportInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite) return fallback;
    return value.round();
  }
  if (value is String) {
    final parsed = num.tryParse(value.trim());
    if (parsed != null) return reportInt(parsed, fallback: fallback);
  }
  return fallback;
}

/// Texto no vacío o [fallback].
String reportStr(Object? value, {String fallback = ''}) {
  if (value == null) return fallback;
  final text = value.toString().trim();
  return text.isEmpty ? fallback : text;
}

bool reportBool(Object? value, {bool fallback = false}) =>
    value is bool ? value : fallback;

List<Map<String, dynamic>> _maps(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

// ---------------------------------------------------------------------------
// Porcentajes y barras
// ---------------------------------------------------------------------------

/// `part / total` acotado a 0..1. Divisiones por cero, NaN o infinito -> 0.
double fractionOf(num part, num total) {
  if (total <= 0 || part.isNaN || total.isNaN || total.isInfinite) return 0;
  final value = part / total;
  if (value.isNaN || value.isInfinite) return 0;
  return value.clamp(0.0, 1.0);
}

/// Porcentaje entero (`part / total * 100`, redondeado). `total <= 0` -> 0.
/// No se acota por arriba: una clase con sobrecupo muestra su valor real.
int percentOf(num part, num total) {
  if (total <= 0 || part.isNaN || total.isNaN || total.isInfinite) return 0;
  final value = part / total * 100;
  if (value.isNaN || value.isInfinite) return 0;
  return math.max(0, value.round());
}

/// Altura de una barra de [value] respecto del máximo de la serie. Un valor
/// en cero (o una serie vacía) devuelve [minHeight]: la barra siempre es
/// visible como un pequeño tope.
double barHeight(
  int value,
  int maxValue, {
  required double maxHeight,
  double minHeight = 4,
}) {
  if (value <= 0 || maxValue <= 0) return minHeight;
  final scaled = value / maxValue * maxHeight;
  return scaled.clamp(minHeight, maxHeight);
}

// ---------------------------------------------------------------------------
// Formatos de dinero (CLP)
// ---------------------------------------------------------------------------

/// "$120K", "$850K", "$3,2M". Menos de mil se muestra tal cual ("$850").
String clpShort(num amount) {
  final value = (amount.isNaN || amount.isInfinite) ? 0 : amount.round();
  final sign = value < 0 ? '-' : '';
  final abs = value.abs();
  if (abs >= 1000000) {
    var text = (abs / 1000000).toStringAsFixed(1).replaceAll('.', ',');
    if (text.endsWith(',0')) text = text.substring(0, text.length - 2);
    return '$sign\$${text}M';
  }
  if (abs >= 1000) return '$sign\$${abs ~/ 1000}K';
  return '$sign\$$abs';
}

/// "1.640": entero con separador de miles chileno (punto), sin depender de
/// locale.
String formatCount(num value) {
  final n = (value.isNaN || value.isInfinite) ? 0 : value.round();
  final digits = n.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${n < 0 ? '-' : ''}$buffer';
}

/// "$3.200.000".
String clpFull(num amount) {
  final text = formatCount(amount);
  return text.startsWith('-') ? '-\$${text.substring(1)}' : '\$$text';
}

// ---------------------------------------------------------------------------
// Fechas
// ---------------------------------------------------------------------------

const _mesesCortos = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Suma días calendario (no de 24 h: robusto frente al cambio de hora).
DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

/// Lunes (a medianoche) de la semana de [d].
DateTime weekStartOf(DateTime d) => addDays(d, -(d.weekday - 1));

DateTime monthStartOf(DateTime d) => DateTime(d.year, d.month, 1);

DateTime addMonths(DateTime d, int months) =>
    DateTime(d.year, d.month + months, 1);

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Semana ISO 8601 (la que contiene el jueves) y su año.
({int year, int week}) isoWeek(DateTime d) {
  final date = DateTime.utc(d.year, d.month, d.day);
  final thursday = date.add(Duration(days: 4 - date.weekday));
  final yearStart = DateTime.utc(thursday.year, 1, 1);
  final week = (thursday.difference(yearStart).inDays / 7).floor() + 1;
  return (year: thursday.year, week: week);
}

/// "Lunes 21 dic".
String dailyTitle(DateTime d) =>
    '${dashWeekdaysLong[d.weekday - 1]} ${d.day} ${_mesesCortos[d.month - 1]}';

/// "21 – 27 dic" o "28 dic – 3 ene" si la semana cruza de mes.
String weekTitle(DateTime start) {
  final end = addDays(start, 6);
  if (start.month == end.month) {
    return '${start.day} – ${end.day} ${_mesesCortos[end.month - 1]}';
  }
  return '${start.day} ${_mesesCortos[start.month - 1]} – '
      '${end.day} ${_mesesCortos[end.month - 1]}';
}

/// "Semana 52 · 2026".
String weekSubtitle(DateTime start) {
  final iso = isoWeek(start);
  return 'Semana ${iso.week} · ${iso.year}';
}

/// "Diciembre".
String monthTitle(DateTime d) {
  final name = dashMonthsLong[d.month - 1];
  return name[0].toUpperCase() + name.substring(1);
}

// ---------------------------------------------------------------------------
// Reporte diario
// ---------------------------------------------------------------------------

class DailyClassData {
  final String hora;
  final int inscritos;
  final int asistieron;
  final int faltas;
  final int porAprobar;
  final int capacidad;
  final bool finalizada;

  const DailyClassData({
    required this.hora,
    required this.inscritos,
    required this.asistieron,
    required this.faltas,
    required this.porAprobar,
    required this.capacidad,
    required this.finalizada,
  });

  factory DailyClassData.fromMap(Map<String, dynamic> map) => DailyClassData(
    hora: reportStr(map['hora'], fallback: '--:--'),
    inscritos: reportInt(map['inscritos']),
    asistieron: reportInt(map['asistieron']),
    faltas: reportInt(map['faltas']),
    porAprobar: reportInt(map['porAprobar']),
    capacidad: reportInt(map['capacidad']),
    finalizada: reportBool(map['finalizada'], fallback: true),
  );

  /// Cupos tomados sobre capacidad (los inscritos cuentan aunque no vayan).
  double get fraccion => fractionOf(inscritos, capacidad);
  int get porcentaje => percentOf(inscritos, capacidad);
}

class DailyReportData {
  final int totalAsistencias;
  final int clasesCompletadas;
  final int clasesTotales;
  final int alumnosNuevos;
  final int pagosRecibidos;
  final int tasaAsistencia;
  final List<DailyClassData> clases;

  const DailyReportData({
    required this.totalAsistencias,
    required this.clasesCompletadas,
    required this.clasesTotales,
    required this.alumnosNuevos,
    required this.pagosRecibidos,
    required this.tasaAsistencia,
    required this.clases,
  });

  factory DailyReportData.fromMap(Map<String, dynamic> map) => DailyReportData(
    totalAsistencias: reportInt(map['totalAsistencias']),
    clasesCompletadas: reportInt(map['clasesCompletadas']),
    clasesTotales: reportInt(map['clasesTotales']),
    alumnosNuevos: reportInt(map['alumnosNuevos']),
    pagosRecibidos: reportInt(map['pagosRecibidos']),
    tasaAsistencia: reportInt(map['tasaAsistencia']),
    clases: _maps(map['clases']).map(DailyClassData.fromMap).toList(),
  );

  /// Capacidad común a todas las clases del día (para el rótulo "cupo 30");
  /// null si hay clases con capacidades distintas o ninguna.
  int? get cupoComun {
    final cupos = {for (final c in clases) c.capacidad};
    return cupos.length == 1 && cupos.first > 0 ? cupos.first : null;
  }
}

// ---------------------------------------------------------------------------
// Reporte semanal
// ---------------------------------------------------------------------------

enum ReportTrend { up, down, stable }

class WeeklyDayData {
  final int asistencias;
  final int capacidad;

  const WeeklyDayData({required this.asistencias, required this.capacidad});

  factory WeeklyDayData.fromMap(Map<String, dynamic> map) => WeeklyDayData(
    asistencias: reportInt(map['asistencias']),
    capacidad: reportInt(map['capacidad']),
  );
}

/// Horario más/menos popular de la semana. `hora == null` = sin dato.
class SchedulePeekData {
  final String? hora;
  final int asistencias;

  const SchedulePeekData({this.hora, this.asistencias = 0});

  bool get hasData => hora != null;

  factory SchedulePeekData.fromObject(Object? value) {
    if (value is! Map) return const SchedulePeekData();
    final hora = reportStr(value['hora']);
    if (hora.isEmpty || hora.toUpperCase() == 'N/A') {
      return const SchedulePeekData();
    }
    return SchedulePeekData(
      hora: hora,
      asistencias: reportInt(value['asistencias']),
    );
  }
}

class WeeklyReportData {
  final int totalAsistencias;
  final int promedioAsistenciaDiaria;
  final int alumnosActivos;
  final int alumnosNuevos;
  final int ingresosSemana;
  final int comparacionSemanaAnterior;
  final ReportTrend tendencia;

  /// Siempre 7 días (lunes a domingo); los que falten en el mapa quedan en 0.
  final List<WeeklyDayData> dias;
  final SchedulePeekData masPopular;
  final SchedulePeekData menosPopular;

  const WeeklyReportData({
    required this.totalAsistencias,
    required this.promedioAsistenciaDiaria,
    required this.alumnosActivos,
    required this.alumnosNuevos,
    required this.ingresosSemana,
    required this.comparacionSemanaAnterior,
    required this.tendencia,
    required this.dias,
    required this.masPopular,
    required this.menosPopular,
  });

  factory WeeklyReportData.fromMap(Map<String, dynamic> map) {
    final comparacion = reportInt(map['comparacionSemanaAnterior']);
    final tendencia = switch (map['tendencia']) {
      'up' => ReportTrend.up,
      'down' => ReportTrend.down,
      'stable' => ReportTrend.stable,
      _ =>
        comparacion > 0
            ? ReportTrend.up
            : comparacion < 0
            ? ReportTrend.down
            : ReportTrend.stable,
    };
    final rawDias = _maps(map['asistenciaPorDia']);
    return WeeklyReportData(
      totalAsistencias: reportInt(map['totalAsistencias']),
      promedioAsistenciaDiaria: reportInt(map['promedioAsistenciaDiaria']),
      alumnosActivos: reportInt(map['alumnosActivos']),
      alumnosNuevos: reportInt(map['alumnosNuevos']),
      ingresosSemana: reportInt(map['ingresosSemana']),
      comparacionSemanaAnterior: comparacion,
      tendencia: tendencia,
      dias: [
        for (var i = 0; i < 7; i++)
          i < rawDias.length
              ? WeeklyDayData.fromMap(rawDias[i])
              : const WeeklyDayData(asistencias: 0, capacidad: 0),
      ],
      masPopular: SchedulePeekData.fromObject(map['claseMasPopular']),
      menosPopular: SchedulePeekData.fromObject(map['claseMenosPopular']),
    );
  }

  int get maxAsistenciasDia =>
      dias.fold<int>(0, (m, d) => math.max(m, d.asistencias));

  /// "+8%", "-3%" o "0%".
  String get tendenciaTexto =>
      '${comparacionSemanaAnterior > 0 ? '+' : ''}$comparacionSemanaAnterior%';
}

// ---------------------------------------------------------------------------
// Reporte mensual
// ---------------------------------------------------------------------------

class ScheduleOccupancyData {
  final String hora;
  final int ocupacion;

  const ScheduleOccupancyData({required this.hora, required this.ocupacion});

  factory ScheduleOccupancyData.fromMap(Map<String, dynamic> map) =>
      ScheduleOccupancyData(
        hora: reportStr(map['hora'], fallback: '--:--'),
        ocupacion: reportInt(map['ocupacion']).clamp(0, 100),
      );
}

class TopDayData {
  final String dia;
  final int asistencias;

  const TopDayData({required this.dia, required this.asistencias});

  factory TopDayData.fromMap(Map<String, dynamic> map) => TopDayData(
    dia: reportStr(map['dia'], fallback: '—'),
    asistencias: reportInt(map['asistencias']),
  );
}

class MonthlyReportData {
  final int totalAsistencias;
  final int promedioAsistenciaDiaria;
  final int alumnosActivos;
  final int alumnosNuevos;
  final int alumnosInactivos;
  final int ingresosMensualidad;
  final int ingresosMatricula;
  final int ingresosTotal;
  final int tasaRetencion;
  final List<ScheduleOccupancyData> ocupacion;
  final List<TopDayData> topDias;

  const MonthlyReportData({
    required this.totalAsistencias,
    required this.promedioAsistenciaDiaria,
    required this.alumnosActivos,
    required this.alumnosNuevos,
    required this.alumnosInactivos,
    required this.ingresosMensualidad,
    required this.ingresosMatricula,
    required this.ingresosTotal,
    required this.tasaRetencion,
    required this.ocupacion,
    required this.topDias,
  });

  factory MonthlyReportData.fromMap(Map<String, dynamic> map) {
    final mensualidad = reportInt(map['ingresosMensualidad']);
    final matricula = reportInt(map['ingresosMatricula']);
    final declarado = reportInt(map['ingresosTotal']);
    return MonthlyReportData(
      totalAsistencias: reportInt(map['totalAsistencias']),
      promedioAsistenciaDiaria: reportInt(map['promedioAsistenciaDiaria']),
      alumnosActivos: reportInt(map['alumnosActivos']),
      alumnosNuevos: reportInt(map['alumnosNuevos']),
      alumnosInactivos: reportInt(map['alumnosInactivos']),
      ingresosMensualidad: mensualidad,
      ingresosMatricula: matricula,
      ingresosTotal: declarado > 0 ? declarado : mensualidad + matricula,
      tasaRetencion: reportInt(map['tasaRetencion']),
      ocupacion: _maps(
        map['clasesOcupacionPromedio'],
      ).map(ScheduleOccupancyData.fromMap).toList(),
      topDias: _maps(
        map['diasConMasAsistencia'],
      ).map(TopDayData.fromMap).take(3).toList(),
    );
  }

  /// Parte de mensualidades y de matrículas sobre el total (0..1). Con ingreso
  /// cero ambas son 0 (el desglose se muestra vacío en lugar de dividir 0/0).
  ({double mensualidad, double matricula}) get desglose => (
    mensualidad: fractionOf(ingresosMensualidad, ingresosTotal),
    matricula: fractionOf(ingresosMatricula, ingresosTotal),
  );

  /// Hay al menos un día con asistencias (si no, el podio no tiene sentido).
  bool get hayAsistencias => topDias.any((d) => d.asistencias > 0);
}
