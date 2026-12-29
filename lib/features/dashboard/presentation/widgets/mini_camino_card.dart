import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/ranking_service.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../growth/presentation/growth_tiers.dart';
import '../../../growth/presentation/viewmodels/growth_viewmodel.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

/// Resumen de Mi Camino para el inicio: luchador del tier, rango, progreso
/// a la siguiente división y racha. Al tocarlo abre el perfil completo.
class MiniCaminoCard extends StatelessWidget {
  final VoidCallback onTap;

  const MiniCaminoCard({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Consumer<GrowthViewModel>(
      builder: (context, vm, _) {
        if (vm.uidCargado == null) {
          // Primera carga: reserva el espacio; si falló, no ocupa nada.
          if (vm.error != null) return const SizedBox.shrink();
          return const DashCard(
            child: SizedBox(
              height: 116,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: DashColors.orange,
                  ),
                ),
              ),
            ),
          );
        }

        final tier = tierParaRango(vm.rango.index);
        final maximo = vm.siguienteRango == null;
        final progreso = maximo
            ? 1.0
            : vm.progresoEnDivision / RankingService.clasesPorDivision;
        final meta = maximo
            ? 'Rango máximo'
            : '${vm.progresoEnDivision} / ${RankingService.clasesPorDivision} clases';
        final conRacha = vm.rachaSemanas > 0;

        return DashCard(
          onTap: onTap,
          gradient: RadialGradient(
            center: const Alignment(-1.1, 0),
            radius: 1.3,
            colors: [tier.color.withValues(alpha: 0.20), DashColors.surface],
            stops: const [0, 0.6],
          ),
          padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
          child: Row(
            children: [
              SizedBox(
                width: 74,
                height: 92,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    Container(
                      width: 74,
                      height: 18,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(40),
                        boxShadow: [
                          BoxShadow(
                            color: tier.color.withValues(alpha: 0.55),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                    ),
                    tier.ilustracion(
                      height: 92,
                      sexo: context.watch<AuthViewModel>().perfilActivoSexo,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const DashLabel('Tu rango'),
                    const SizedBox(height: 3),
                    Text(
                      vm.rango.nombre.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dashDisplay(
                        size: 28,
                        color: tier.color,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progreso.clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: Colors.white.withValues(alpha: 0.09),
                        valueColor: AlwaysStoppedAnimation(tier.color),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          meta,
                          style: TextStyle(
                            fontSize: 13,
                            color: DashColors.muted,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.local_fire_department_rounded,
                              size: 17,
                              color: conRacha
                                  ? DashColors.orange
                                  : Colors.white.withValues(alpha: 0.3),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${vm.rachaSemanas} sem.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: conRacha
                                    ? const Color(0xFFFFB070)
                                    : Colors.white.withValues(alpha: 0.4),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.35),
              ),
            ],
          ),
        );
      },
    );
  }
}
