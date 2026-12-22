import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/coach_tour.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/onboarding/onboarding_tours.dart';

/// Encabezado del inicio admin: logo del tigre con aro naranja, fecha, título
/// y los botones de QR y campana.
class AdminHomeHeader extends StatelessWidget {
  final DateTime now;
  final VoidCallback? onQr;

  /// Campana de notificaciones; si es null no se muestra.
  final Widget? campana;

  const AdminHomeHeader({
    super.key,
    required this.now,
    this.onQr,
    this.campana,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        children: [
          const _TigerLogo(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  dashFechaLarga(now).toLowerCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.1,
                    color: DashColors.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'PANEL ADMIN',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(
                    size: 25,
                    weight: FontWeight.w700,
                    letterSpacing: 1,
                    height: 1.05,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TourTarget(
            id: TourIds.adminQr,
            child: DashRoundButton(
              icon: Icons.qr_code_scanner_rounded,
              tooltip: 'Códigos QR',
              onTap: onQr,
            ),
          ),
          if (campana != null) ...[
            const SizedBox(width: 4),
            TourTarget(id: TourIds.adminCampana, child: campana!),
          ],
        ],
      ),
    );
  }
}

class _TigerLogo extends StatelessWidget {
  const _TigerLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black,
        boxShadow: [
          BoxShadow(
            color: DashColors.orange.withValues(alpha: 0.9),
            spreadRadius: 2,
          ),
          BoxShadow(
            color: DashColors.orange.withValues(alpha: 0.45),
            blurRadius: 22,
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/canvas.jpeg',
          width: 46,
          height: 46,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}
