import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/ranking_service.dart';
import '../growth_tiers.dart';
import '../viewmodels/growth_viewmodel.dart';
import '../widgets/fighter_avatar.dart';
import '../widgets/mission_card.dart';
import '../widgets/rank_progress_card.dart';
import '../widgets/rank_up_overlay.dart';
import '../widgets/streak_card.dart';

/// Tab "Mi Camino": progresión gamificada del alumno derivada de sus
/// clases asistidas.
class MiCaminoPage extends StatefulWidget {
  /// Solo para tests: evita tocar FirebaseAuth cuando el ViewModel ya
  /// viene precargado con este uid.
  final String? uidOverride;

  const MiCaminoPage({super.key, this.uidOverride});

  @override
  State<MiCaminoPage> createState() => _MiCaminoPageState();
}

class _MiCaminoPageState extends State<MiCaminoPage> {
  bool _overlayEnPantalla = false;

  String? get _uid =>
      widget.uidOverride ?? FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = context.read<GrowthViewModel>();
      final uid = _uid;
      // Recargar si nunca cargó o si cambió la cuenta (el VM vive todo el
      // ciclo de la app en el MultiProvider).
      if (uid != null && vm.uidCargado != uid && !vm.loading) {
        vm.cargar(uid);
      }
    });
  }

  Future<void> _mostrarRankUpSiCorresponde(GrowthViewModel vm) async {
    final rango = vm.rankUpPendiente;
    if (rango == null || _overlayEnPantalla) return;
    _overlayEnPantalla = true;
    await RankUpOverlay.mostrar(context, rango);
    await vm.confirmarRankUpVisto();
    _overlayEnPantalla = false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'MI CAMINO',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 4,
          ),
        ),
        centerTitle: true,
      ),
      body: Consumer<GrowthViewModel>(
        builder: (context, vm, _) {
          if (vm.loading && vm.uidCargado == null) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF6A00)),
            );
          }
          if (vm.error != null && vm.uidCargado == null) {
            return _ErrorState(
              mensaje: vm.error!,
              onReintentar: () {
                final uid = _uid;
                if (uid != null) vm.cargar(uid);
              },
            );
          }

          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _mostrarRankUpSiCorresponde(vm),
          );

          final tier = tierParaRango(vm.rango.index);
          final progreso = vm.siguienteRango == null
              ? 1.0
              : vm.progresoEnDivision / RankingService.clasesPorDivision;

          return RefreshIndicator(
            color: const Color(0xFFFF6A00),
            onRefresh: () async {
              final uid = _uid;
              if (uid != null) {
                await vm.cargar(uid);
                if (context.mounted && vm.error != null) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(vm.error!)));
                }
              }
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
              children: [
                Center(
                  child: FighterAvatar(tier: tier, progreso: progreso),
                ),
                const SizedBox(height: 14),
                RankProgressCard(
                  rango: vm.rango,
                  siguiente: vm.siguienteRango,
                  clasesParaSiguiente: vm.clasesParaSiguiente,
                  colorTier: tier.color,
                ),
                if (vm.clasesTotales == 0) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Tu camino comienza con la primera clase',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                StreakCard(semanas: vm.rachaSemanas),
                const SizedBox(height: 22),
                Text(
                  'MISIONES DE LA SEMANA',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.5,
                  ),
                ),
                const SizedBox(height: 10),
                for (final m in vm.misiones) MissionCard(mision: m),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        valor: '${vm.clasesTotales}',
                        etiqueta: 'Clases totales',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatTile(
                        valor: '${vm.misionesHistoricas}',
                        etiqueta: 'Misiones cumplidas',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String valor;
  final String etiqueta;

  const _StatTile({required this.valor, required this.etiqueta});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          Text(
            valor,
            style: const TextStyle(
              color: Color(0xFFFF6A00),
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            etiqueta,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String mensaje;
  final VoidCallback onReintentar;

  const _ErrorState({required this.mensaje, required this.onReintentar});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wifi_off_rounded,
            color: Colors.white.withValues(alpha: 0.4),
            size: 42,
          ),
          const SizedBox(height: 12),
          Text(
            mensaje,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onReintentar,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}
