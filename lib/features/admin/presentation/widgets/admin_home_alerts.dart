import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'admin_home_logic.dart';

/// Sección "ALERTAS IMPORTANTES": contador, una tarjeta por alerta y, si no
/// hay ninguna, un estado vacío "Todo en orden".
class AdminHomeAlerts extends StatelessWidget {
  final List<AdminAlerta> alertas;
  final ValueChanged<AdminHomeDestino>? onTap;

  const AdminHomeAlerts({super.key, required this.alertas, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashSectionHeader(
          'Alertas importantes',
          trailing: alertas.isEmpty ? null : _CountChip(alertas.length),
        ),
        if (alertas.isEmpty)
          const _AllClear()
        else
          for (final a in alertas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _AlertTile(
                alerta: a,
                onTap: onTap == null ? null : () => onTap!(a.destino),
              ),
            ),
      ],
    );
  }
}

class _CountChip extends StatelessWidget {
  final int count;

  const _CountChip(this.count);

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 26),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DashColors.red.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Text(
        '$count',
        style: dashDisplay(
          size: 13,
          color: const Color(0xFFF87171),
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

IconData _iconoDe(AdminAlertaTipo tipo) => switch (tipo) {
  AdminAlertaTipo.asistenciasPorAprobar => Icons.fact_check_outlined,
  AdminAlertaTipo.pagosPendientes => Icons.payments_outlined,
  AdminAlertaTipo.alumnosPorAprobar => Icons.person_add_alt_1_outlined,
  AdminAlertaTipo.membresiasPorVencer => Icons.event_busy_outlined,
  AdminAlertaTipo.claseCasiLlena => Icons.warning_amber_rounded,
};

class _AlertTile extends StatelessWidget {
  final AdminAlerta alerta;
  final VoidCallback? onTap;

  const _AlertTile({required this.alerta, this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = alerta.tono == AdminAlertaTono.rojo
        ? DashColors.red
        : DashColors.amber;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        decoration: BoxDecoration(
          color: DashColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(_iconoDe(alerta.tipo), size: 22, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alerta.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    alerta.subtitulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: DashColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: DashColors.orange.withValues(alpha: 0.7),
                  width: 1.5,
                ),
              ),
              child: Text(
                alerta.accion,
                maxLines: 1,
                style: dashDisplay(
                  size: 14,
                  color: DashColors.orange,
                  letterSpacing: 2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AllClear extends StatelessWidget {
  const _AllClear();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DashColors.green.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: DashColors.green.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded,
              size: 24,
              color: DashColors.green,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Todo en orden',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'No hay nada pendiente por revisar',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: DashColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
