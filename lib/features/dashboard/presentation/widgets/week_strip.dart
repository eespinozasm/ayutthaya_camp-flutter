import 'package:flutter/material.dart';

import '../../domain/dashboard_logic.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

/// Los 7 días de la semana con un indicador por día: asistida, agendada,
/// perdida o libre. Hoy se resalta en naranja.
class WeekStrip extends StatelessWidget {
  final List<DiaSemana> dias;

  const WeekStrip({super.key, required this.dias});

  String get _resumen {
    final asistidas = dias.where((d) => d.estado == EstadoDia.asistida).length;
    final agendadas = dias.where((d) => d.estado == EstadoDia.agendada).length;
    if (asistidas == 0 && agendadas == 0) return 'Sin clases esta semana';
    final partes = <String>[
      if (asistidas > 0)
        '$asistidas ${asistidas == 1 ? 'asistida' : 'asistidas'}',
      if (agendadas > 0)
        '$agendadas ${agendadas == 1 ? 'agendada' : 'agendadas'}',
    ];
    return partes.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return DashCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const DashLabel('Esta semana'),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  _resumen,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: DashColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final d in dias) _Dia(dia: d)],
          ),
        ],
      ),
    );
  }
}

class _Dia extends StatelessWidget {
  final DiaSemana dia;

  const _Dia({required this.dia});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          dia.letra,
          style: dashDisplay(
            size: 13,
            weight: FontWeight.w700,
            color: dia.esHoy
                ? DashColors.orange
                : Colors.white.withValues(alpha: 0.45),
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 6),
        _Punto(dia: dia),
      ],
    );
  }
}

class _Punto extends StatelessWidget {
  final DiaSemana dia;

  const _Punto({required this.dia});

  @override
  Widget build(BuildContext context) {
    final asistida = dia.estado == EstadoDia.asistida;
    final agendada = dia.estado == EstadoDia.agendada;
    final perdida = dia.estado == EstadoDia.perdida;

    final Color borde;
    if (dia.esHoy) {
      borde = DashColors.orange;
    } else if (asistida) {
      borde = DashColors.green;
    } else if (agendada) {
      borde = DashColors.amber;
    } else if (perdida) {
      borde = DashColors.red.withValues(alpha: 0.55);
    } else {
      borde = Colors.white.withValues(alpha: 0.10);
    }

    Widget? contenido;
    if (asistida) {
      contenido = const Icon(
        Icons.check_rounded,
        size: 18,
        color: Colors.white,
      );
    } else if (agendada) {
      contenido = Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: DashColors.amber,
          shape: BoxShape.circle,
        ),
      );
    } else if (perdida) {
      contenido = const Icon(
        Icons.close_rounded,
        size: 16,
        color: DashColors.red,
      );
    }

    return Container(
      width: 35,
      height: 35,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: asistida ? DashColors.green : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(color: borde, width: 1.5),
        boxShadow: [
          if (dia.esHoy)
            BoxShadow(
              color: DashColors.orange.withValues(alpha: 0.18),
              spreadRadius: 4,
            ),
          if (asistida && !dia.esHoy)
            BoxShadow(
              color: DashColors.green.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: contenido,
    );
  }
}
