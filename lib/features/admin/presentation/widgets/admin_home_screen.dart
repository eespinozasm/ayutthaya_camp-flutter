import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/coach_tour.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/onboarding/onboarding_tours.dart';
import 'admin_home_alerts.dart';
import 'admin_home_classes_rail.dart';
import 'admin_home_header.dart';
import 'admin_home_hero.dart';
import 'admin_home_logic.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';

/// Pantalla completa del inicio admin. No sabe de Firestore ni de Provider:
/// recibe los datos ya calculados, lo que permite probarla con datos de
/// mentira.
class AdminHomeScreen extends StatelessWidget {
  /// Primera carga en curso (muestra el estado de carga).
  final bool loading;

  /// Error de carga (reemplaza al contenido).
  final String? errorMsg;
  final AdminHomeData data;
  final DateTime now;
  final Future<void> Function() onRefresh;
  final VoidCallback? onOpenQr;
  final Widget? campana;
  final ValueChanged<AdminHomeDestino>? onNavigate;

  const AdminHomeScreen({
    super.key,
    this.loading = false,
    this.errorMsg,
    required this.data,
    required this.now,
    required this.onRefresh,
    this.onOpenQr,
    this.campana,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final mostrarContenido = !loading && errorMsg == null;
    final alertas = mostrarContenido
        ? construirAlertas(data, now)
        : const <AdminAlerta>[];

    return Scaffold(
      backgroundColor: DashColors.bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminHomeHeader(now: now, onQr: onOpenQr, campana: campana),
              const SizedBox(height: 18),
              Expanded(
                child: loading
                    ? const _LoadingState()
                    : errorMsg != null
                    ? _ErrorState(message: errorMsg!)
                    : _Content(
                        data: data,
                        alertas: alertas,
                        now: now,
                        onRefresh: onRefresh,
                        onNavigate: onNavigate,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  final AdminHomeData data;
  final List<AdminAlerta> alertas;
  final DateTime now;
  final Future<void> Function() onRefresh;
  final ValueChanged<AdminHomeDestino>? onNavigate;

  const _Content({
    required this.data,
    required this.alertas,
    required this.now,
    required this.onRefresh,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: DashColors.orange,
      backgroundColor: DashColors.surface,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: dashNavClearance(context, extra: 24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TourTarget(
                    id: TourIds.adminResumen,
                    child: AdminHomeHero(data: data),
                  ),
                  TourTarget(
                    id: TourIds.adminAlertas,
                    child: AdminHomeAlerts(alertas: alertas, onTap: onNavigate),
                  ),
                ],
              ),
            ),
            AdminHomeClassesRail(
              clases: data.clases,
              now: now,
              onVerTodas: onNavigate == null
                  ? null
                  : () => onNavigate!(AdminHomeDestino.clases),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: DashColors.orange,
            ),
          ),
          const SizedBox(height: 16),
          const DashLabel('Cargando panel'),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;

  const _ErrorState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: DashColors.red.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 28,
                color: DashColors.red,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'NO SE PUDO CARGAR EL PANEL',
              textAlign: TextAlign.center,
              style: dashDisplay(
                size: 20,
                weight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: DashColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
