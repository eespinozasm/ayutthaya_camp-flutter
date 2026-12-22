// lib/features/auth/presentation/pages/login_page.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

// 👇 importa las navbars
import 'package:ayutthaya_camp/features/dashboard/presentation/pages/main_nav_bar.dart';
import 'package:ayutthaya_camp/features/admin/presentation/pages/admin_main_nav_bar.dart';
import 'package:ayutthaya_camp/core/services/auth_email_service.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../widgets/auth_logic.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_sheets.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/session_guard.dart';
import 'force_password_change_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _onLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final email = _email.text.trim();
      final pass = _password.text.trim();
      final authVM = context.read<AuthViewModel>();

      // 1) Login usando AuthViewModel
      final success = await authVM.login(email: email, password: pass);

      if (!success) {
        if (!mounted) return;
        showAuthSnack(context, authVM.error ?? 'Error de autenticación');
        setState(() => _loading = false);
        return;
      }

      // 2) Validar verificación de email (excepto para admin o emails que empiezan con "admin")
      final user = authVM.currentUser;
      if (mustBlockUnverifiedLogin(
        hasUser: user != null,
        emailVerified: user?.emailVerified ?? false,
        isAdmin: authVM.isAdmin,
        email: email,
      )) {
        await authVM.logout();
        if (!mounted) return;

        await showEmailNotVerifiedSheet(
          context,
          email: email,
          onResend: _onResendVerification,
        );
        if (mounted) setState(() => _loading = false);
        return;
      }

      if (!mounted) return;
      showAuthSnack(
        context,
        authVM.isAdmin ? 'Bienvenido Admin!' : 'Inicio de sesión exitoso',
        kind: AuthSnackKind.success,
      );

      // 3) Redirigir según el rol. Las cuentas creadas con contraseña
      //    temporal deben cambiarla antes de entrar.
      final Widget destination = authVM.mustChangePassword
          ? const ForcePasswordChangePage()
          : authVM.isAdmin
          ? const SessionGuard(child: AdminMainNavBar())
          : const SessionGuard(child: MainNavBar());

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => destination),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (mounted) showAuthSnack(context, loginErrorMessage(e.code));
    } catch (e) {
      if (mounted) showAuthSnack(context, 'Error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Reenvía el correo de verificación con la plantilla profesional
  /// (Cloud Function + Resend, la misma del registro).
  /// Nota: Para enviarlo, el usuario debe estar autenticado; hacemos un login silencioso.
  Future<void> _onResendVerification() async {
    try {
      final email = _email.text.trim();
      final pass = _password.text.trim();

      // Login silencioso para autenticar al usuario
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: pass,
      );

      // Enviar con la Cloud Function + Resend (NO el email nativo de
      // Firebase, que usa la plantilla por defecto y suele caer en spam).
      try {
        await AuthEmailService().sendVerificationEmail();
      } finally {
        // Logout siempre, incluso si falla el envío
        await FirebaseAuth.instance.signOut();
      }

      if (mounted) {
        showAuthSnack(
          context,
          'Correo de verificación enviado. Revisa tu bandeja de entrada y spam.',
          kind: AuthSnackKind.success,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        showAuthSnack(context, 'No se pudo reenviar: ${e.message ?? e.code}');
      }
    } catch (e) {
      if (mounted) {
        showAuthSnack(context, e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _loading;

    return AuthScaffold(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Logo con brillo + marca
            const AuthBrandHeader(),
            const SizedBox(height: 26),

            AuthCard(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'INICIAR SESIÓN',
                    textAlign: TextAlign.center,
                    style: dashDisplay(size: 28, letterSpacing: 1.4),
                  ),
                  const SizedBox(height: 16),
                  DashTextField(
                    controller: _email,
                    label: 'Email',
                    hint: 'tu@email.com',
                    icon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    validator: validateLoginEmail,
                  ),
                  const SizedBox(height: 12),
                  DashTextField(
                    controller: _password,
                    label: 'Contraseña',
                    hint: '••••••••',
                    obscureText: _obscurePassword,
                    suffix: AuthVisibilityToggle(
                      obscured: _obscurePassword,
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    validator: validateLoginPassword,
                  ),
                  // Olvidaste tu contraseña (dentro del card)
                  Align(
                    alignment: Alignment.centerRight,
                    child: AuthLink(
                      '¿Olvidaste tu contraseña?',
                      fontSize: 13,
                      onTap: busy
                          ? null
                          : () => Navigator.pushNamed(
                              context,
                              '/forgot-password',
                            ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  DashButton(
                    label: 'Ingresar',
                    height: 54,
                    fontSize: 20,
                    loading: busy,
                    onPressed: _onLogin,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Footer
            const AuthDividerLabel('¿No tienes cuenta?'),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: AuthOutlineButton(
                label: 'Crear cuenta nueva',
                onPressed: busy
                    ? null
                    : () => Navigator.pushNamed(context, '/register'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
