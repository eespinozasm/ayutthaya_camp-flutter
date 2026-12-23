import 'package:flutter/material.dart';

import '../../../../core/ui/dash_style.dart';

/// Barra superior del inicio del alumno: logo, saludo con el nombre y, a la
/// derecha, la campana y el perfil.
///
/// El nombre tiene prioridad sobre el ancho: aquí no va nada más. El estado
/// de la membresía vive en la tarjeta del plan (`DashboardPlanCard`); cuando
/// estuvo en esta barra dejaba el nombre en dos letras.
class DashboardTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String? nombre;
  final bool actualizando;
  final Widget? campana;
  final Widget perfil;

  const DashboardTopBar({
    super.key,
    required this.nombre,
    required this.perfil,
    this.campana,
    this.actualizando = false,
  });

  static const double _alto = 72;

  @override
  Size get preferredSize => const Size.fromHeight(_alto);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: DashColors.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: _alto,
      titleSpacing: 20,
      title: _HeaderTitle(nombre: nombre),
      actions: [
        if (actualizando)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8.0),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: DashColors.orange,
              ),
            ),
          ),
        if (campana != null) ...[campana!, const SizedBox(width: 4)],
        perfil,
        const SizedBox(width: 20),
      ],
    );
  }
}

class _HeaderTitle extends StatelessWidget {
  final String? nombre;

  const _HeaderTitle({required this.nombre});

  @override
  Widget build(BuildContext context) {
    final h = DateTime.now().hour;
    final saludo = h < 12
        ? 'Buenos días,'
        : h < 20
        ? 'Buenas tardes,'
        : 'Buenas noches,';
    final primerNombre = (nombre ?? '').trim().split(RegExp(r'\s+')).first;
    final conNombre = primerNombre.isNotEmpty;

    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: DashColors.orange.withValues(alpha: 0.9),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: DashColors.orange.withValues(alpha: 0.45),
                blurRadius: 22,
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/images/canvas.jpeg',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.fitness_center,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                conNombre ? saludo : 'Bienvenido a',
                style: TextStyle(fontSize: 13, color: DashColors.muted),
              ),
              Text(
                conNombre ? primerNombre.toUpperCase() : 'AYUTTHAYA CAMP',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: dashDisplay(
                  size: 25,
                  weight: FontWeight.w700,
                  letterSpacing: 0.5,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
