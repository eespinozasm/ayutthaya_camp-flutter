import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/coach_tour.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/pages/admin_announcements_page.dart';
import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/session_home.dart';

import '../widgets/admin_perfil_widgets.dart';
import 'admin_create_admin_page.dart';
import 'admin_qr_codes_page.dart';

/// Pestaña Perfil del panel admin: identidad, accesos de gestión y cierre de
/// sesión.
class AdminPerfilPage extends StatelessWidget {
  const AdminPerfilPage({super.key});

  void _abrir(BuildContext context, Widget pagina) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => pagina));
  }

  @override
  Widget build(BuildContext context) {
    final authVM = context.watch<AuthViewModel>();
    final user = authVM.currentUser;

    return Scaffold(
      backgroundColor: DashColors.bg,
      body: AdminPerfilView(
        displayName: user?.displayName,
        email: user?.email,
        onAnuncios: () => _abrir(context, const AdminAnnouncementsPage()),
        onCodigoQr: () => _abrir(context, const AdminQRCodesPage()),
        onCrearAdmin: () => _abrir(context, const AdminCreateAdminPage()),
        onVerComoAlumno: authVM.canSwitchView
            ? () => cambiarVista(context, comoAlumno: true)
            : null,
        onRepetirRecorrido: () => TourHost.maybeOf(context)?.iniciar(),
        onLogout: () async {
          await authVM.logout();
          if (context.mounted) {
            Navigator.of(
              context,
            ).pushNamedAndRemoveUntil('/login', (route) => false);
          }
        },
      ),
    );
  }
}
