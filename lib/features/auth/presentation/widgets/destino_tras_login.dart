import 'package:flutter/material.dart';

import '../pages/completar_sexo_page.dart';
import '../pages/force_password_change_page.dart';
import '../viewmodels/auth_viewmodel.dart';
import 'session_home.dart';

/// Primera pantalla de una sesión abierta, en orden de bloqueo:
/// contraseña temporal pendiente, sexo sin declarar, y si nada aplica la app
/// (panel admin o alumno).
Widget destinoTrasLogin(AuthViewModel auth) {
  if (auth.mustChangePassword) return const ForcePasswordChangePage();
  if (auth.needsSexo) return const CompletarSexoPage();
  return sessionHome(auth);
}
