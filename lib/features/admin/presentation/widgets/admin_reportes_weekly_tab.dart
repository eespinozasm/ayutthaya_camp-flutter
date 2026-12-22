import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import 'admin_reportes_common.dart';
import 'admin_reportes_logic.dart';

/// Pestaña "Semanal" de Reportes: KPIs, gráfico de asistencia diaria y
/// análisis de horarios.
class AdminReportesWeeklyTab extends StatefulWidget {
  final AdminReportStreamFactory reportFor;

  /// false cuando la pestaña está oculta: se pausa la consulta periódica.
  final bool active;

  /// Reloj inyectable (tests). Por defecto `DateTime.now`.
  final DateTime Function()? now;

  const AdminReportesWeeklyTab({
    super.key,
    required this.reportFor,
    this.active = true,
    this.now,
  });

  @override
  State<AdminReportesWeeklyTab> createState() => _AdminReportesWeeklyTabState();
}

class _AdminReportesWeeklyTabState extends State<AdminReportesWeeklyTab> {
  late DateTime _weekStart;
  late Stream<Map<String, dynamic>> _stream;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _weekStart = weekStartOf(_now);
    _stream = widget.reportFor(_weekStart);
  }

  void _setWeek(DateTime weekStart) {
    setState(() {
      _weekStart = weekStart;
      _stream = widget.reportFor(weekStart);
    });
  }

  void _reload() => setState(() => _stream = widget.reportFor(_weekStart));

  @override
  Widget build(BuildContext context) {
    final currentWeek = weekStartOf(_now);
    final isCurrentWeek = sameDay(_weekStart, currentWeek);
    // Se compara por día calendario (restar fechas en horas se descuadra con
    // el cambio de hora).
    final today = dateOnly(_now);
    int? todayIndex;
    for (var i = 0; i < 7; i++) {
      if (sameDay(addDays(_weekStart, i), today)) todayIndex = i;
    }

    return Column(
      children: [
        AdminReportesPeriodSelector(
          title: weekTitle(_weekStart),
          subtitle: weekSubtitle(_weekStart),
          previousTooltip: 'Semana anterior',
          nextTooltip: 'Semana siguiente',
          onPrevious: () => _setWeek(addDays(_weekStart, -7)),
          onNext: () => _setWeek(addDays(_weekStart, 7)),
          onReset: isCurrentWeek ? null : () => _setWeek(currentWeek),
          resetLabel: 'Semana actual',
        ),
        Expanded(
          child: AdminReportesLiveData<WeeklyReportData>(
            stream: _stream,
            active: widget.active,
            parse: WeeklyReportData.fromMap,
            onRetry: _reload,
            builder: (context, data) => _WeeklyContent(
              data: data,
              weekStart: _weekStart,
              todayIndex: todayIndex,
            ),
          ),
        ),
      ],
    );
  }
}

class _WeeklyContent extends StatelessWidget {
  final WeeklyReportData data;
  final DateTime weekStart;
  final int? todayIndex;

  const _WeeklyContent({
    required this.data,
    required this.weekStart,
    required this.todayIndex,
  });

  @override
  Widget build(BuildContext context) {
    final trendChip = switch (data.tendencia) {
      ReportTrend.up => const DashDeltaChip('Sube'),
      ReportTrend.down => const DashDeltaChip('Baja', kind: DashDeltaKind.down),
      ReportTrend.stable => const DashDeltaChip(
        'Igual',
        kind: DashDeltaKind.neutral,
      ),
    };

    return ListView(
      padding: adminReportesScrollPaddingOf(context),
      children: [
        AdminReportesKpiGrid(
          cards: [
            DashKpiCard(
              accent: DashColors.orange,
              label: 'Asistencias',
              value: formatCount(data.totalAsistencias),
              sub: '~${formatCount(data.promedioAsistenciaDiaria)} por día',
            ),
            DashKpiCard(
              accent: DashColors.green,
              label: 'Alumnos activos',
              value: formatCount(data.alumnosActivos),
              sub: '+${formatCount(data.alumnosNuevos)} esta semana',
            ),
            DashKpiCard(
              accent: DashColors.amber,
              label: 'Ingresos',
              value: clpShort(data.ingresosSemana),
              sub: 'CLP',
            ),
            DashKpiCard(
              accent: adminReportesBlue,
              label: 'Tendencia',
              value: data.tendenciaTexto,
              sub: 'vs semana anterior',
              chip: trendChip,
            ),
          ],
        ),
        AdminReportesSectionHeader(
          'Asistencia diaria',
          trailing: todayIndex != null ? 'hoy en naranja' : null,
        ),
        DashCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: AdminReportesWeekChart(
            dias: data.dias,
            weekStart: weekStart,
            todayIndex: todayIndex,
          ),
        ),
        const AdminReportesSectionHeader(
          'Análisis de horarios',
          padding: EdgeInsets.fromLTRB(2, 18, 2, 8),
        ),
        _InsightCard(
          label: 'Más popular',
          peek: data.masPopular,
          icon: Icons.trending_up_rounded,
          accent: DashColors.green,
          iconBackground: DashColors.green,
          valueColor: const Color(0xFF34D399),
        ),
        const SizedBox(height: 8),
        _InsightCard(
          label: 'Oportunidad de mejora',
          peek: data.menosPopular,
          icon: Icons.trending_down_rounded,
          accent: DashColors.amber,
          iconBackground: const Color(0xFFF59E0B),
          valueColor: DashColors.amber,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Gráfico de asistencia diaria
// ---------------------------------------------------------------------------

/// Barras LUN-DOM: valor encima, hoy en naranja con brillo, días en cero como
/// un pequeño tope gris (siempre visibles) y líneas guía tenues. Las alturas
/// son relativas al día con más asistencias de la semana.
class AdminReportesWeekChart extends StatelessWidget {
  static const double chartHeight = 112;
  static const double maxBarHeight = 84;

  final List<WeeklyDayData> dias;
  final DateTime weekStart;

  /// 0..6 si hoy cae en esta semana.
  final int? todayIndex;

  const AdminReportesWeekChart({
    super.key,
    required this.dias,
    required this.weekStart,
    this.todayIndex,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = dias.fold<int>(
      0,
      (m, d) => d.asistencias > m ? d.asistencias : m,
    );
    return Column(
      children: [
        SizedBox(
          height: chartHeight,
          child: CustomPaint(
            painter: _GuidesPainter(),
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _ChartBar(
                      index: i,
                      weekday: dashWeekdaysLong[i],
                      value: i < dias.length ? dias[i].asistencias : 0,
                      maxValue: maxValue,
                      isToday: todayIndex == i,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _DayLabel(
                    label: dashWeekdayShort[i],
                    day: addDays(weekStart, i).day,
                    isToday: todayIndex == i,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChartBar extends StatelessWidget {
  final int index;
  final String weekday;
  final int value;
  final int maxValue;
  final bool isToday;

  const _ChartBar({
    required this.index,
    required this.weekday,
    required this.value,
    required this.maxValue,
    required this.isToday,
  });

  @override
  Widget build(BuildContext context) {
    final zero = value <= 0;
    final height = barHeight(
      value,
      maxValue,
      maxHeight: AdminReportesWeekChart.maxBarHeight,
    );
    final BoxDecoration decoration;
    if (zero) {
      decoration = BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(3),
      );
    } else {
      decoration = BoxDecoration(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(9),
          topRight: Radius.circular(9),
          bottomLeft: Radius.circular(4),
          bottomRight: Radius.circular(4),
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isToday
              ? const [Color(0xFFFF8534), Color(0xFFE85A0A)]
              : [
                  const Color(0xFFFF8534).withValues(alpha: 0.55),
                  const Color(0xFFE85A0A).withValues(alpha: 0.28),
                ],
        ),
        boxShadow: isToday
            ? [
                BoxShadow(
                  color: DashColors.orange.withValues(alpha: 0.45),
                  blurRadius: 18,
                ),
              ]
            : null,
      );
    }

    return Semantics(
      label: '$weekday: $value asistencias',
      excludeSemantics: true,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          width: 34,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$value',
                  maxLines: 1,
                  style: dashDisplay(
                    size: 13,
                    weight: FontWeight.w700,
                    color: isToday
                        ? DashColors.orange
                        : Colors.white.withValues(alpha: 0.65),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Container(
                key: ValueKey('adminReportesBar$index'),
                width: 30,
                height: height,
                decoration: decoration,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayLabel extends StatelessWidget {
  final String label;
  final int day;
  final bool isToday;

  const _DayLabel({
    required this.label,
    required this.day,
    required this.isToday,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: dashDisplay(
              size: 13,
              weight: FontWeight.w700,
              letterSpacing: 1.3,
              color: isToday
                  ? DashColors.orange
                  : Colors.white.withValues(alpha: 0.5),
            ),
          ),
        ),
        const SizedBox(height: 1),
        Text(
          '$day',
          maxLines: 1,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isToday
                ? DashColors.orange.withValues(alpha: 0.7)
                : Colors.white.withValues(alpha: 0.35),
          ),
        ),
      ],
    );
  }
}

/// Línea base y dos guías punteadas tenues (a ~1/3 y ~2/3 desde arriba).
class _GuidesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final dashed = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (final fraction in const [0.34, 0.67]) {
      final y = size.height * fraction;
      for (var x = 0.0; x < size.width; x += 7) {
        canvas.drawLine(
          Offset(x, y),
          Offset((x + 3.5).clamp(0, size.width), y),
          dashed,
        );
      }
    }
    final base = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      base,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Análisis de horarios
// ---------------------------------------------------------------------------

class _InsightCard extends StatelessWidget {
  final String label;
  final SchedulePeekData peek;
  final IconData icon;
  final Color accent;
  final Color iconBackground;
  final Color valueColor;

  const _InsightCard({
    required this.label,
    required this.peek,
    required this.icon,
    required this.accent,
    required this.iconBackground,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
        gradient: LinearGradient(
          stops: const [0, 0.8],
          colors: [accent.withValues(alpha: 0.13), DashColors.surface],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(
                    size: 12,
                    weight: FontWeight.w700,
                    letterSpacing: 1.9,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  peek.hora ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(
                    size: 26,
                    color: peek.hasData
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.4),
                  ),
                ),
              ],
            ),
          ),
          if (peek.hasData) ...[
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${peek.asistencias}',
                  maxLines: 1,
                  style: dashDisplay(size: 24, color: valueColor),
                ),
                Text(
                  'asistencias',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
