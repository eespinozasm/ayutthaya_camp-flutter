import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/utils/validators.dart';
import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_main_nav_bar.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/pages/main_nav_bar.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../widgets/auth_logic.dart';
import '../widgets/auth_password_requirements.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/session_guard.dart';
import 'login_page.dart';

/// Cambio de contraseña obligatorio al primer login.
///
/// Las cuentas creadas por un administrador nacen con una contraseña
/// temporal y `mustChangePassword: true`: esta pantalla bloquea el acceso
/// a la app hasta definir una contraseña propia. No se puede retroceder;
/// la única salida alternativa es cerrar sesión.
class ForcePasswordChangePage extends StatefulWidget {
  /// Correo que se muestra en el texto (por defecto el del usuario actual de
  /// FirebaseAuth). Solo se inyecta en tests.
  @visibleForTesting
  final String? email;

  const ForcePasswordChangePage({super.key, this.email});

  @override
  State<ForcePasswordChangePage> createState() =>
      _ForcePasswordChangePageState();
}

class _ForcePasswordChangePageState extends State<ForcePasswordChangePage> {
  final _formKey = GlobalKey<FormState>();
  final _passCtrl = TextEditingController();
  final _repeatPassCtrl = TextEditingController();

  bool _saving = false;
  bool _obscurePass = true;
  bool _obscureRepeat = true;

  @override
  void dispose() {
    _passCtrl.dispose();
    _repeatPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _onSubmit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final authVM = context.read<AuthViewModel>();

    try {
      await authVM.changeTemporaryPassword(_passCtrl.text.trim());

      if (!mounted) return;
      showAuthSnack(
        context,
        'Contraseña actualizada. ¡Bienvenido!',
        kind: AuthSnackKind.success,
      );

      final Widget destination = authVM.isAdmin
          ? const SessionGuard(child: AdminMainNavBar())
          : const SessionGuard(child: MainNavBar());
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => destination),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      showAuthSnack(context, forcePasswordErrorMessage(e.code));
    } catch (e) {
      if (!mounted) return;
      showAuthSnack(
        context,
        'No se pudo cambiar la contraseña. Intenta de nuevo.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onLogout() async {
    await context.read<AuthViewModel>().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final email =
        widget.email ?? FirebaseAuth.instance.currentUser?.email ?? '';

    return PopScope(
      canPop:
          false, // No hay vuelta atrás: la contraseña temporal debe cambiarse
      child: AuthScaffold(
        maxWidth: 480,
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 14),
              const AuthHeroIcon(icon: Icons.password_rounded),
              const SizedBox(height: 22),
              const AuthTitle('Crea tu contraseña'),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: AuthSubtitle(
                  'Tu cuenta $email fue creada con una contraseña '
                  'temporal. Por seguridad debes definir una propia '
                  'antes de continuar.',
                ),
              ),
              const SizedBox(height: 26),

              AuthCard(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DashTextField(
                      controller: _passCtrl,
                      label: 'Nueva contraseña',
                      hint: '••••••••••',
                      obscureText: _obscurePass,
                      suffix: AuthVisibilityToggle(
                        obscured: _obscurePass,
                        onPressed: () =>
                            setState(() => _obscurePass = !_obscurePass),
                      ),
                      validator: Validators.validatePassword,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: AuthPasswordRequirements(controller: _passCtrl),
                    ),
                    const SizedBox(height: 12),
                    DashTextField(
                      controller: _repeatPassCtrl,
                      label: 'Confirmar contraseña',
                      hint: '••••••••••',
                      obscureText: _obscureRepeat,
                      suffix: AuthVisibilityToggle(
                        obscured: _obscureRepeat,
                        onPressed: () =>
                            setState(() => _obscureRepeat = !_obscureRepeat),
                      ),
                      validator: (v) =>
                          Validators.validatePasswordMatch(v, _passCtrl.text),
                    ),
                    const SizedBox(height: 16),
                    DashButton(
                      label: 'Guardar y continuar',
                      height: 54,
                      fontSize: 19,
                      loading: _saving,
                      onPressed: _onSubmit,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: AuthLink(
                  'Cerrar sesión',
                  color: Colors.white.withValues(alpha: 0.55),
                  onTap: _saving ? null : _onLogout,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
