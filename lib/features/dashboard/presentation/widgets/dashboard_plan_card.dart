import 'package:flutter/material.dart';

import '../../../../core/ui/dash_style.dart';

/// Tarjeta del plan en el inicio del alumno: estado de la membresía arriba y
/// plan, clases y vigencia debajo. Solo se muestra con los cobros activos.
class DashboardPlanCard extends StatelessWidget {
  final String planNombre;
  final int clasesRestantes;
  final String vigenciaHasta;

  /// Estado de la membresía: va aquí y no en la barra superior, donde le
  /// quitaba el ancho al nombre del alumno.
  final bool estaActivo;
  final String? membershipStatus;
  final VoidCallback onEstadoTap;

  const DashboardPlanCard({
    super.key,
    required this.planNombre,
    required this.clasesRestantes,
    required this.vigenciaHasta,
    required this.estaActivo,
    required this.membershipStatus,
    required this.onEstadoTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 16, 16, 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1A1A1A),
            const Color(0xFF1A1A1A).withValues(alpha: 0.9),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFF6A00).withValues(alpha: 0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6A00).withValues(alpha: 0.1),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: DashLabel('Tu membresía')),
              MembershipStatusChip(
                estaActivo: estaActivo,
                membershipStatus: membershipStatus,
                onTap: onEstadoTap,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _InfoChip(
                  label: 'Plan',
                  value: planNombre,
                  icon: Icons.fitness_center,
                ),
                Container(
                  width: 1,
                  height: 50,
                  color: Colors.white.withValues(alpha: 0.1),
                ),
                _InfoChip(
                  label: 'Clases',
                  value: '$clasesRestantes',
                  icon: Icons.confirmation_num_outlined,
                ),
                Container(
                  width: 1,
                  height: 50,
                  color: Colors.white.withValues(alpha: 0.1),
                ),
                _InfoChip(
                  label: 'Vigencia',
                  value: vigenciaHasta,
                  icon: Icons.calendar_today,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _InfoChip({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFFFF6A00).withValues(alpha: 0.25),
                const Color(0xFFFF8534).withValues(alpha: 0.15),
              ],
            ),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF6A00).withValues(alpha: 0.2),
                blurRadius: 10,
              ),
            ],
          ),
          child: Icon(icon, color: const Color(0xFFFF6A00), size: 28),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.6),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

/// Estado de la membresía en una palabra. Al tocarlo lleva a Pagos.
class MembershipStatusChip extends StatelessWidget {
  final bool estaActivo;
  final String? membershipStatus;
  final VoidCallback onTap;

  const MembershipStatusChip({
    super.key,
    required this.estaActivo,
    required this.membershipStatus,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Determinar color, icono y texto basado en el estado
    Color bgColor;
    Color textColor;
    IconData icon;
    String statusText;

    if (estaActivo) {
      bgColor = Colors.green.withValues(alpha: 0.2);
      textColor = Colors.green;
      icon = Icons.check_circle;
      statusText = 'Activa';
    } else if (membershipStatus == 'expired' ||
        membershipStatus == 'inactive') {
      bgColor = Colors.red.withValues(alpha: 0.2);
      textColor = Colors.red;
      icon = Icons.cancel;
      statusText = 'Vencida';
    } else if (membershipStatus == 'pending') {
      bgColor = Colors.orange.withValues(alpha: 0.2);
      textColor = Colors.orange;
      icon = Icons.pending;
      statusText = 'Pendiente';
    } else {
      bgColor = Colors.grey.withValues(alpha: 0.2);
      textColor = Colors.grey;
      icon = Icons.info_outline;
      statusText = 'Sin activar';
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: textColor.withValues(alpha: 0.5), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: textColor, size: 16),
            const SizedBox(width: 6),
            Text(
              statusText,
              style: TextStyle(
                color: textColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
