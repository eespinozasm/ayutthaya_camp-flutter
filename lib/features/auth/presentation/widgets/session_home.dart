import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../admin/presentation/pages/admin_main_nav_bar.dart';
import '../../../dashboard/presentation/pages/main_nav_bar.dart';
import '../viewmodels/auth_viewmodel.dart';
import 'session_guard.dart';

/// Pantalla inicial de una sesión abierta: panel admin o app de alumno.
Widget sessionHome(AuthViewModel auth) => SessionGuard(
  child: auth.showsAdminPanel ? const AdminMainNavBar() : const MainNavBar(),
);

/// Pasa del panel admin a la app de alumno o al revés (cuentas con ambas).
Future<void> cambiarVista(
  BuildContext context, {
  required bool comoAlumno,
}) async {
  final auth = context.read<AuthViewModel>();
  final navigator = Navigator.of(context);
  await auth.setStudentView(comoAlumno);
  navigator.pushAndRemoveUntil(
    MaterialPageRoute<void>(builder: (_) => sessionHome(auth)),
    (route) => false,
  );
}
