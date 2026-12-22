import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

import 'admin_perfil_common.dart';
import 'admin_perfil_logic.dart';

/// Contenido de la pestaña Perfil del panel admin. Solo presenta: los datos y
/// las acciones llegan por parámetros (la página los toma del AuthViewModel).
class AdminPerfilView extends StatelessWidget {
  final String? displayName;
  final String? email;
  final VoidCallback onAnuncios;
  final VoidCallback onCodigoQr;
  final VoidCallback onCrearAdmin;

  /// Null si la cuenta es solo de admin.
  final VoidCallback? onVerComoAlumno;
  final VoidCallback onRepetirRecorrido;

  /// Se invoca solo cuando el admin confirma en la hoja "Cerrar sesión".
  final Future<void> Function() onLogout;

  const AdminPerfilView({
    super.key,
    required this.displayName,
    required this.email,
    required this.onAnuncios,
    required this.onCodigoQr,
    required this.onCrearAdmin,
    this.onVerComoAlumno,
    required this.onRepetirRecorrido,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DashPageHeader(
              title: 'Perfil',
              subtitle: 'Panel de administración',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  18,
                  22,
                  18,
                  dashNavClearance(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Identidad(
                      inicial: adminPerfilInicial(email),
                      nombre: adminPerfilNombre(displayName),
                      email: email ?? '',
                    ),
                    const SizedBox(height: 24),
                    if (onVerComoAlumno != null)
                      _AccessRow(
                        icon: Icons.swap_horiz_rounded,
                        color: DashColors.green,
                        title: 'Ver como alumno',
                        subtitle: 'Tus reservas, tus clases y Mi Camino',
                        onTap: onVerComoAlumno!,
                      ),
                    _AccessRow(
                      icon: Icons.campaign_outlined,
                      color: DashColors.orange,
                      title: 'Anuncios a alumnos',
                      subtitle: 'Avisos y suspensiones con notificación',
                      onTap: onAnuncios,
                    ),
                    _AccessRow(
                      icon: Icons.qr_code_2_rounded,
                      color: AdminAccent.blue,
                      title: 'Código QR del gimnasio',
                      subtitle: 'Imprimir o mostrar en pantalla completa',
                      onTap: onCodigoQr,
                    ),
                    _AccessRow(
                      icon: Icons.group_add_outlined,
                      color: AdminAccent.purple,
                      title: 'Crear administrador',
                      subtitle: 'Cuenta con contraseña temporal',
                      onTap: onCrearAdmin,
                    ),
                    const DashSectionHeader('Ajustes'),
                    _AccessRow(
                      icon: Icons.explore_outlined,
                      color: DashColors.orange,
                      title: 'Repetir recorrido',
                      subtitle: 'Vuelve a ver cómo usar el panel',
                      onTap: onRepetirRecorrido,
                    ),
                    const SizedBox(height: 8),
                    _LogoutRow(onLogout: onLogout),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Identidad extends StatelessWidget {
  final String inicial;
  final String nombre;
  final String email;

  const _Identidad({
    required this.inicial,
    required this.nombre,
    required this.email,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 104,
          height: 104,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFF7A1A), Color(0xFFE85A0A)],
            ),
            boxShadow: [
              const BoxShadow(color: DashColors.bg, spreadRadius: 4),
              BoxShadow(
                color: DashColors.orange.withValues(alpha: 0.6),
                spreadRadius: 6,
              ),
              BoxShadow(
                color: DashColors.orange.withValues(alpha: 0.35),
                blurRadius: 34,
                spreadRadius: 6,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Text(inicial, style: dashDisplay(size: 46)),
        ),
        const SizedBox(height: 26),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            nombre.toUpperCase(),
            maxLines: 1,
            style: dashDisplay(size: 30, letterSpacing: 1.2),
          ),
        ),
        if (email.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            email,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: DashColors.muted),
          ),
        ],
        const SizedBox(height: 10),
        const AdminChip.orange('Administrador'),
      ],
    );
  }
}

class _AccessRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _AccessRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: title,
        child: DashCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 24, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: DashColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 24,
                color: Colors.white.withValues(alpha: 0.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoutRow extends StatelessWidget {
  final Future<void> Function() onLogout;

  const _LogoutRow({required this.onLogout});

  Future<void> _onTap(BuildContext context) async {
    final confirm = await showAdminLogoutSheet(context);
    if (confirm && context.mounted) await onLogout();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: DashColors.line)),
      ),
      child: Semantics(
        button: true,
        label: 'Cerrar sesión',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _onTap(context),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 16, horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.logout_rounded, size: 22, color: Color(0xFFF87171)),
                SizedBox(width: 10),
                Text(
                  'Cerrar sesión',
                  style: TextStyle(
                    color: Color(0xFFF87171),
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hoja de confirmación de cierre de sesión. Devuelve true solo si el admin
/// toca "Cerrar sesión".
Future<bool> showAdminLogoutSheet(BuildContext context) async {
  final confirmado = await showDashSheet<bool>(
    context,
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'CERRAR SESIÓN',
          textAlign: TextAlign.center,
          style: dashDisplay(size: 28, letterSpacing: 0.8),
        ),
        const SizedBox(height: 10),
        Text(
          '¿Estás seguro de que deseas cerrar sesión?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14.5,
            height: 1.35,
            color: DashColors.muted,
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: AdminFitButton(
                label: 'Cancelar',
                kind: AdminFitButtonKind.secondary,
                height: 50,
                fontSize: 17,
                onPressed: () => Navigator.pop(ctx, false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AdminFitButton(
                label: 'Cerrar sesión',
                kind: AdminFitButtonKind.danger,
                height: 50,
                fontSize: 17,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return confirmado == true;
}
