import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import 'agendar_logic.dart';

/// Abre el calendario del mes completo como un panel que cae desde [top]
/// (bajo el encabezado) sobre un scrim. Devuelve el día elegido o null si se
/// cierra sin elegir.
Future<DateTime?> showAgendarMonthSheet(
  BuildContext context, {
  required double top,
  required DateTime selected,
  required DateTime today,
  required DateTime lastDay,
  required bool Function(DateTime day) hasClasses,
  required bool Function(DateTime day) hasBooking,
}) {
  return showGeneralDialog<DateTime>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar calendario',
    barrierColor: Colors.black.withValues(alpha: 0.62),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) {
      return SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, top, 12, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: AgendarMonthPanel(
                selected: selected,
                today: today,
                lastDay: lastDay,
                hasClasses: hasClasses,
                hasBooking: hasBooking,
                onSelect: (d) => Navigator.of(dialogContext).pop(d),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.04),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Panel del mes: cabecera con flechas, calendario restilado, leyenda y la
/// acción "IR A HOY". Mantiene el `TableCalendar` de la pantalla.
class AgendarMonthPanel extends StatefulWidget {
  final DateTime selected;
  final DateTime today;

  /// Último día agendable (el primero es [today]).
  final DateTime lastDay;
  final bool Function(DateTime day) hasClasses;
  final bool Function(DateTime day) hasBooking;
  final ValueChanged<DateTime> onSelect;

  const AgendarMonthPanel({
    super.key,
    required this.selected,
    required this.today,
    required this.lastDay,
    required this.hasClasses,
    required this.hasBooking,
    required this.onSelect,
  });

  @override
  State<AgendarMonthPanel> createState() => _AgendarMonthPanelState();
}

class _AgendarMonthPanelState extends State<AgendarMonthPanel> {
  late DateTime _focused;

  DateTime get _primerDia => soloFecha(widget.today);
  DateTime get _ultimoDia => soloFecha(widget.lastDay);

  @override
  void initState() {
    super.initState();
    _focused = acotarAlRango(widget.selected, _primerDia, _ultimoDia);
  }

  bool get _puedeRetroceder =>
      _focused.year * 12 + _focused.month >
      _primerDia.year * 12 + _primerDia.month;

  bool get _puedeAvanzar =>
      _focused.year * 12 + _focused.month <
      _ultimoDia.year * 12 + _ultimoDia.month;

  void _irAMes(int delta) {
    final destino = DateTime(_focused.year, _focused.month + delta, 1);
    setState(() {
      _focused = acotarAlRango(destino, _primerDia, _ultimoDia);
    });
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: 60,
            offset: const Offset(0, 30),
          ),
        ],
      ),
      child: Material(
        color: const Color(0xFF171717),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Cabecera(
                  titulo: mesAnioLargo(_focused),
                  onPrev: _puedeRetroceder ? () => _irAMes(-1) : null,
                  onNext: _puedeAvanzar ? () => _irAMes(1) : null,
                ),
                const SizedBox(height: 4),
                TableCalendar(
                  firstDay: _primerDia,
                  lastDay: _ultimoDia,
                  focusedDay: _focused,
                  currentDay: _primerDia,
                  locale: 'es_ES',
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  calendarFormat: CalendarFormat.month,
                  availableGestures: AvailableGestures.horizontalSwipe,
                  headerVisible: false,
                  rowHeight: 46,
                  daysOfWeekHeight: 30,
                  selectedDayPredicate: (day) => mismoDia(day, widget.selected),
                  onDaySelected: (selectedDay, _) =>
                      widget.onSelect(soloFecha(selectedDay)),
                  onPageChanged: (focusedDay) {
                    setState(() => _focused = focusedDay);
                  },
                  calendarBuilders: CalendarBuilders(
                    dowBuilder: (context, day) => Center(
                      child: Text(
                        dashWeekdayShort[day.weekday - 1],
                        style: dashDisplay(
                          size: 12.5,
                          weight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.45),
                          letterSpacing: 1.75,
                        ),
                      ),
                    ),
                    prioritizedBuilder: (context, day, focusedDay) {
                      final dia = soloFecha(day);
                      return _CeldaDia(
                        dia: dia,
                        fueraDeMes: dia.month != focusedDay.month,
                        fueraDeRango: !enRangoAgendable(
                          dia,
                          _primerDia,
                          _ultimoDia,
                        ),
                        seleccionado: mismoDia(dia, widget.selected),
                        hoy: mismoDia(dia, _primerDia),
                        conClases: widget.hasClasses(dia),
                        conReserva: widget.hasBooking(dia),
                      );
                    },
                  ),
                ),
                _Leyenda(onIrAHoy: () => widget.onSelect(_primerDia)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cabecera extends StatelessWidget {
  final String titulo;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  const _Cabecera({
    required this.titulo,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          _Flecha(
            icono: Icons.chevron_left_rounded,
            etiqueta: 'Mes anterior',
            onTap: onPrev,
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  titulo,
                  style: dashDisplay(size: 26, letterSpacing: 1.5),
                ),
              ),
            ),
          ),
          _Flecha(
            icono: Icons.chevron_right_rounded,
            etiqueta: 'Mes siguiente',
            onTap: onNext,
          ),
        ],
      ),
    );
  }
}

class _Flecha extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final VoidCallback? onTap;

  const _Flecha({
    required this.icono,
    required this.etiqueta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activa = onTap != null;
    return Semantics(
      button: true,
      enabled: activa,
      label: etiqueta,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: activa ? 1 : 0.3,
          child: Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF232323),
            ),
            child: Icon(
              icono,
              size: 22,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
        ),
      ),
    );
  }
}

class _CeldaDia extends StatelessWidget {
  final DateTime dia;
  final bool fueraDeMes;
  final bool fueraDeRango;
  final bool seleccionado;
  final bool hoy;
  final bool conClases;
  final bool conReserva;

  const _CeldaDia({
    required this.dia,
    required this.fueraDeMes,
    required this.fueraDeRango,
    required this.seleccionado,
    required this.hoy,
    required this.conClases,
    required this.conReserva,
  });

  @override
  Widget build(BuildContext context) {
    // Los días de otro mes solo se insinúan: sin puntos ni selección.
    if (fueraDeMes) {
      return Center(
        child: Text(
          '${dia.day}',
          style: dashDisplay(
            size: 19,
            weight: FontWeight.w700,
            color: Colors.white.withValues(alpha: 0.2),
          ),
        ),
      );
    }

    final sinClases = !fueraDeRango && !conClases;
    final atenuado = fueraDeRango || sinClases;
    final sel = seleccionado && !fueraDeRango;

    final Color colorNumero = sel
        ? Colors.white
        : hoy
        ? const Color(0xFFFFAB40)
        : Colors.white;

    return Opacity(
      opacity: sel ? 1 : (atenuado ? 0.35 : 1),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 36,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sel ? DashColors.orange : null,
              borderRadius: BorderRadius.circular(12),
              border: !sel && hoy
                  ? Border.all(color: DashColors.orange, width: 1.5)
                  : null,
              boxShadow: sel
                  ? [
                      BoxShadow(
                        color: DashColors.orange.withValues(alpha: 0.5),
                        blurRadius: 16,
                      ),
                    ]
                  : null,
            ),
            child: Text(
              '${dia.day}',
              style: dashDisplay(
                size: 19,
                weight: FontWeight.w700,
                color: colorNumero,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 2,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!fueraDeRango && conClases) _Punto(agendarPuntoClases),
                if (conReserva) _Punto(agendarPuntoReserva),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Punto extends StatelessWidget {
  final Color color;

  const _Punto(this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _Leyenda extends StatelessWidget {
  final VoidCallback onIrAHoy;

  const _Leyenda({required this.onIrAHoy});

  @override
  Widget build(BuildContext context) {
    final estilo = TextStyle(fontSize: 12.5, color: DashColors.muted);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: DashColors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _LeyendaItem(
                      color: agendarPuntoClases,
                      texto: 'Hay clases',
                      estilo: estilo,
                    ),
                    const SizedBox(width: 16),
                    _LeyendaItem(
                      color: agendarPuntoReserva,
                      texto: 'Tienes clase',
                      estilo: estilo,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onIrAHoy,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'IR A HOY',
                style: dashDisplay(
                  size: 14,
                  weight: FontWeight.w700,
                  color: DashColors.orange,
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeyendaItem extends StatelessWidget {
  final Color color;
  final String texto;
  final TextStyle estilo;

  const _LeyendaItem({
    required this.color,
    required this.texto,
    required this.estilo,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(texto, maxLines: 1, style: estilo),
      ],
    );
  }
}
