import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import 'admin_reportes_common.dart';
import 'admin_reportes_logic.dart';

/// Pestaña "Mensual" de Reportes: KPIs, desglose de ingresos, ocupación por
/// horario y días con más asistencia.
class AdminReportesMonthlyTab extends StatefulWidget {
  final AdminReportStreamFactory reportFor;

  /// false cuando la pestaña está oculta: se pausa la consulta periódica.
  final bool active;

  /// Reloj inyectable (tests). Por defecto `DateTime.now`.
  final DateTime Function()? now;

  const AdminReportesMonthlyTab({
    super.key,
    required this.reportFor,
    this.active = true,
    this.now,
  });

  @override
  State<AdminReportesMonthlyTab> createState() =>
      _AdminReportesMonthlyTabState();
}

class _AdminReportesMonthlyTabState extends State<AdminReportesMonthlyTab> {
  late DateTime _month;
  late Stream<Map<String, dynamic>> _stream;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _month = monthStartOf(_now);
    _stream = widget.reportFor(_month);
  }

  void _setMonth(DateTime month) {
    setState(() {
      _month = month;
      _stream = widget.reportFor(month);
    });
  }

  void _reload() => setState(() => _stream = widget.reportFor(_month));

  @override
  Widget build(BuildContext context) {
    final current = monthStartOf(_now);
    final isCurrentMonth = sameDay(_month, current);
    return Column(
      children: [
        AdminReportesPeriodSelector(
          title: monthTitle(_month),
          subtitle: isCurrentMonth
              ? '${_month.year} · mes en curso'
              : '${_month.year}',
          previousTooltip: 'Mes anterior',
          nextTooltip: 'Mes siguiente',
          onPrevious: () => _setMonth(addMonths(_month, -1)),
          onNext: () => _setMonth(addMonths(_month, 1)),
          onReset: isCurrentMonth ? null : () => _setMonth(current),
          resetLabel: 'Mes actual',
        ),
        Expanded(
          child: AdminReportesLiveData<MonthlyReportData>(
            stream: _stream,
            active: widget.active,
            parse: MonthlyReportData.fromMap,
            onRetry: _reload,
            builder: (context, data) => _MonthlyContent(data: data),
          ),
        ),
      ],
    );
  }
}

class _MonthlyContent extends StatelessWidget {
  final MonthlyReportData data;

  const _MonthlyContent({required this.data});

  @override
  Widget build(BuildContext context) {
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
              sub: '+${formatCount(data.alumnosNuevos)} nuevos',
            ),
            DashKpiCard(
              accent: DashColors.amber,
              label: 'Ingresos',
              value: clpShort(data.ingresosTotal),
              sub: 'CLP',
            ),
            DashKpiCard(
              accent: adminReportesBlue,
              label: 'Retención',
              value: '${data.tasaRetencion}%',
              sub: '${formatCount(data.alumnosInactivos)} bajas',
            ),
          ],
        ),
        const AdminReportesSectionHeader('Desglose de ingresos'),
        _IncomeCard(data: data),
        const AdminReportesSectionHeader(
          'Ocupación por horario',
          padding: EdgeInsets.fromLTRB(2, 18, 2, 8),
        ),
        DashCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: data.ocupacion.isEmpty
              ? const AdminReportesMessage(
                  compact: true,
                  icon: Icons.schedule_rounded,
                  title: 'Sin horarios con clases',
                  message: 'No hubo clases en el período para calcular.',
                )
              : Column(
                  children: [
                    for (final item in data.ocupacion)
                      AdminReportesHBar(
                        label: item.hora,
                        fraction: item.ocupacion / 100,
                        value: '${item.ocupacion}%',
                      ),
                  ],
                ),
        ),
        const AdminReportesSectionHeader(
          'Días con más asistencia',
          padding: EdgeInsets.fromLTRB(2, 18, 2, 8),
        ),
        if (data.hayAsistencias)
          _Podium(days: data.topDias)
        else
          const DashCard(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: AdminReportesMessage(
              compact: true,
              icon: Icons.emoji_events_outlined,
              title: 'Sin asistencias registradas',
              message: 'Aún no hay asistencias en este mes.',
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Desglose de ingresos
// ---------------------------------------------------------------------------

const _incomeGradient = LinearGradient(
  colors: [Color(0xFFE85A0A), Color(0xFFFF8534)],
);

class _IncomeCard extends StatelessWidget {
  final MonthlyReportData data;

  const _IncomeCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final split = data.desglose;
    return DashCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Total',
                style: TextStyle(fontSize: 13, color: DashColors.muted),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    clpFull(data.ingresosTotal),
                    maxLines: 1,
                    style: dashDisplay(size: 26),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _StackBar(mensualidad: split.mensualidad, matricula: split.matricula),
          const SizedBox(height: 9),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: _LegendItem(
                  dot: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _incomeGradient,
                  ),
                  label: 'Mensualidades',
                  value: clpShort(data.ingresosMensualidad),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: _LegendItem(
                  dot: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: adminReportesBlue,
                  ),
                  label: 'Matrículas',
                  value: clpShort(data.ingresosMatricula),
                ),
              ),
            ],
          ),
          if (data.ingresosTotal <= 0) ...[
            const SizedBox(height: 8),
            Text(
              'Sin pagos aprobados en este período.',
              style: TextStyle(fontSize: 12, color: DashColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Barra apilada mensualidades | matrículas. Con ingreso cero muestra solo
/// el riel vacío.
class _StackBar extends StatelessWidget {
  final double mensualidad;
  final double matricula;

  const _StackBar({required this.mensualidad, required this.matricula});

  @override
  Widget build(BuildContext context) {
    var a = (mensualidad * 1000).round();
    var b = (matricula * 1000).round();
    // Un tramo con dinero nunca desaparece por redondeo.
    if (mensualidad > 0 && a == 0) a = 1;
    if (matricula > 0 && b == 0) b = 1;

    return ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: SizedBox(
        height: 14,
        child: (a + b) == 0
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              )
            : Row(
                // Sin stretch los tramos (DecoratedBox sin hijo) miden 0 de
                // alto y la barra no se vería.
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (a > 0)
                    Expanded(
                      flex: a,
                      child: const DecoratedBox(
                        key: ValueKey('adminReportesStackMensualidad'),
                        decoration: BoxDecoration(gradient: _incomeGradient),
                      ),
                    ),
                  if (a > 0 && b > 0) const SizedBox(width: 3),
                  if (b > 0)
                    Expanded(
                      flex: b,
                      child: const DecoratedBox(
                        key: ValueKey('adminReportesStackMatricula'),
                        decoration: BoxDecoration(color: adminReportesBlue),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final BoxDecoration dot;
  final String label;
  final String value;

  const _LegendItem({
    required this.dot,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 9, height: 9, decoration: dot),
          const SizedBox(width: 7),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(fontSize: 13, color: DashColors.muted),
          ),
          const SizedBox(width: 5),
          Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Podio de días
// ---------------------------------------------------------------------------

class _Podium extends StatelessWidget {
  final List<TopDayData> days;

  const _Podium({required this.days});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _PodiumTile(position: i + 1, day: days[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _PodiumTile extends StatelessWidget {
  final int position;
  final TopDayData day;

  const _PodiumTile({required this.position, required this.day});

  @override
  Widget build(BuildContext context) {
    final first = position == 1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: first ? null : adminReportesSurface2,
        gradient: first
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  DashColors.orange.withValues(alpha: 0.2),
                  adminReportesSurface2,
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: first
              ? DashColors.orange.withValues(alpha: 0.45)
              : DashColors.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$position.º',
            style: dashDisplay(
              size: 13,
              letterSpacing: 1.8,
              color: first ? DashColors.orange : DashColors.muted,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              day.dia.toUpperCase(),
              maxLines: 1,
              style: dashDisplay(size: 21, letterSpacing: 0.6, height: 1.1),
            ),
          ),
          Text(
            '${day.asistencias} asist.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: DashColors.muted),
          ),
        ],
      ),
    );
  }
}
