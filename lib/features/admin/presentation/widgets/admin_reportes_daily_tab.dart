import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import 'admin_reportes_common.dart';
import 'admin_reportes_logic.dart';

/// Pestaña "Diario" de Reportes: KPIs del día y asistencia por horario.
class AdminReportesDailyTab extends StatefulWidget {
  final AdminReportStreamFactory reportFor;

  /// false cuando la pestaña está oculta: se pausa la consulta periódica.
  final bool active;

  /// Reloj inyectable (tests). Por defecto `DateTime.now`.
  final DateTime Function()? now;

  const AdminReportesDailyTab({
    super.key,
    required this.reportFor,
    this.active = true,
    this.now,
  });

  @override
  State<AdminReportesDailyTab> createState() => _AdminReportesDailyTabState();
}

class _AdminReportesDailyTabState extends State<AdminReportesDailyTab> {
  late DateTime _date;
  late Stream<Map<String, dynamic>> _stream;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _date = dateOnly(_now);
    _stream = widget.reportFor(_date);
  }

  void _setDate(DateTime date) {
    setState(() {
      _date = date;
      _stream = widget.reportFor(date);
    });
  }

  void _reload() => setState(() => _stream = widget.reportFor(_date));

  @override
  Widget build(BuildContext context) {
    final isToday = sameDay(_date, _now);
    return Column(
      children: [
        AdminReportesPeriodSelector(
          title: dailyTitle(_date),
          subtitle: isToday ? '${_date.year} · hoy' : '${_date.year}',
          previousTooltip: 'Día anterior',
          nextTooltip: 'Día siguiente',
          onPrevious: () => _setDate(addDays(_date, -1)),
          onNext: () => _setDate(addDays(_date, 1)),
          onReset: isToday ? null : () => _setDate(dateOnly(_now)),
          resetLabel: 'Ir a hoy',
        ),
        Expanded(
          child: AdminReportesLiveData<DailyReportData>(
            stream: _stream,
            active: widget.active,
            parse: DailyReportData.fromMap,
            onRetry: _reload,
            builder: (context, data) => _DailyContent(data: data),
          ),
        ),
      ],
    );
  }
}

class _DailyContent extends StatelessWidget {
  final DailyReportData data;

  const _DailyContent({required this.data});

  @override
  Widget build(BuildContext context) {
    final cupo = data.cupoComun;
    return ListView(
      padding: adminReportesScrollPaddingOf(context),
      children: [
        AdminReportesKpiGrid(
          cards: [
            DashKpiCard(
              accent: DashColors.orange,
              label: 'Asistencias',
              value: formatCount(data.totalAsistencias),
              sub: '${data.tasaAsistencia}% de ocupación',
            ),
            DashKpiCard(
              accent: DashColors.green,
              label: 'Clases',
              value: formatCount(data.clasesCompletadas),
              unit: '/${formatCount(data.clasesTotales)}',
              sub: 'completadas',
            ),
            DashKpiCard(
              accent: adminReportesBlue,
              label: 'Nuevos alumnos',
              value: formatCount(data.alumnosNuevos),
              sub: data.alumnosNuevos == 0 ? 'sin registros hoy' : 'registros',
              chip: data.alumnosNuevos > 0
                  ? DashDeltaChip('+${data.alumnosNuevos}')
                  : null,
            ),
            DashKpiCard(
              accent: DashColors.amber,
              label: 'Ingresos',
              value: clpShort(data.pagosRecibidos),
              sub: 'CLP',
            ),
          ],
        ),
        AdminReportesSectionHeader(
          'Asistencia por clase',
          trailing: cupo == null ? null : 'cupo $cupo',
        ),
        DashCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: data.clases.isEmpty
              ? const AdminReportesMessage(
                  compact: true,
                  icon: Icons.event_available_outlined,
                  title: 'Sin clases con reservas',
                  message: 'No hay reservas registradas para este día.',
                )
              : Column(
                  children: [
                    for (final clase in data.clases) _ClassRow(clase: clase),
                  ],
                ),
        ),
      ],
    );
  }
}

class _ClassRow extends StatelessWidget {
  final DailyClassData clase;

  const _ClassRow({required this.clase});

  @override
  Widget build(BuildContext context) {
    final details = <InlineSpan>[];
    void add(String text, Color color) {
      if (details.isNotEmpty) {
        details.add(
          TextSpan(
            text: '  ·  ',
            style: TextStyle(color: DashColors.muted),
          ),
        );
      }
      details.add(
        TextSpan(
          text: text,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      );
    }

    if (clase.asistieron > 0) {
      add('${clase.asistieron} asistieron', const Color(0xFF34D399));
    }
    if (clase.porAprobar > 0) {
      add('${clase.porAprobar} por aprobar', DashColors.amber);
    }
    if (clase.finalizada && clase.faltas > 0) {
      add(
        '${clase.faltas} falta${clase.faltas > 1 ? 's' : ''}',
        const Color(0xFFF87171),
      );
    }

    return Column(
      children: [
        AdminReportesHBar(
          label: clase.hora,
          fraction: clase.fraccion,
          value: '${clase.inscritos} · ${clase.porcentaje}%',
        ),
        if (details.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(56, 0, 0, 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(children: details),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }
}
