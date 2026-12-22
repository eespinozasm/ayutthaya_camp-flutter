import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui/coach_tour.dart';
import '../auth/presentation/viewmodels/auth_viewmodel.dart';
import 'onboarding_service.dart';
import 'onboarding_tours.dart';

/// Conecta el recorrido de una vista con la cuenta que tiene la sesión.
class OnboardingHost extends StatelessWidget {
  final OnboardingTour tour;

  /// Lleva a la pestaña Inicio, donde parten los recorridos.
  final VoidCallback irAlInicio;
  final Widget child;

  const OnboardingHost({
    super.key,
    required this.tour,
    required this.irAlInicio,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    String? uid() => context.read<AuthViewModel>().currentUser?.uid;

    return TourHost(
      pasos: tour.pasos,
      yaVisto: () async {
        final id = uid();
        return id == null || await OnboardingService().yaVisto(id, tour);
      },
      alTerminar: ({required saltado}) async {
        final id = uid();
        if (id == null) return;
        await OnboardingService().marcarVisto(id, tour, saltado: saltado);
      },
      antesDeRepetir: irAlInicio,
      child: child,
    );
  }
}
