import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:ayutthaya_camp/core/services/auth_email_service.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_widgets.dart';

/// Página para verificación de email (hoy no está enlazada desde ninguna
/// ruta, pero se mantiene con el mismo diseño que el resto del acceso).
class EmailVerificationPage extends StatefulWidget {
  /// FirebaseAuth a usar (por defecto la instancia real). Solo se inyecta en
  /// tests.
  @visibleForTesting
  final FirebaseAuth? auth;

  const EmailVerificationPage({super.key, this.auth});

  @override
  State<EmailVerificationPage> createState() => _EmailVerificationPageState();
}

class _EmailVerificationPageState extends State<EmailVerificationPage> {
  late final FirebaseAuth _auth = widget.auth ?? FirebaseAuth.instance;
  bool _isSendingEmail = false;
  bool _isCheckingVerification = false;

  /// Envía email de verificación con la plantilla profesional
  /// (Cloud Function + Resend, la misma del registro)
  Future<void> _sendVerificationEmail() async {
    setState(() => _isSendingEmail = true);

    try {
      await AuthEmailService().sendVerificationEmail();

      if (mounted) {
        showAuthSnack(
          context,
          'Email enviado. Revisa tu bandeja de entrada.',
          kind: AuthSnackKind.success,
          icon: Icons.check_circle,
        );
      }
    } catch (e) {
      if (mounted) {
        showAuthSnack(
          context,
          e.toString().replaceAll('Exception: ', ''),
          icon: Icons.error_outline,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSendingEmail = false);
      }
    }
  }

  /// Verifica si el email ya fue verificado
  Future<void> _checkEmailVerified() async {
    setState(() => _isCheckingVerification = true);

    try {
      // Recargar datos del usuario
      await _auth.currentUser?.reload();

      final user = _auth.currentUser;

      if (user?.emailVerified ?? false) {
        if (mounted) {
          // Email verificado, navegar al dashboard
          showAuthSnack(
            context,
            '¡Email verificado correctamente! 🎉',
            kind: AuthSnackKind.success,
            icon: Icons.verified,
          );

          // Navegar al dashboard (ajusta según tu routing)
          Navigator.pushReplacementNamed(context, '/dashboard');
        }
      } else {
        if (mounted) {
          showAuthSnack(
            context,
            'Email aún no verificado. Revisa tu correo.',
            kind: AuthSnackKind.warning,
            icon: Icons.info_outline,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        showAuthSnack(context, 'Error: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingVerification = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          // Icono
          const AuthHeroIcon(icon: Icons.mark_email_unread_outlined),
          const SizedBox(height: 22),

          // Título
          const AuthTitle('Verifica tu email'),
          const SizedBox(height: 10),

          // Descripción
          const AuthSubtitle('Hemos enviado un correo de verificación a:'),
          const SizedBox(height: 6),
          Text(
            user?.email ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 26),

          // Instrucciones
          const AuthCard(
            padding: EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DashLabel('Instrucciones'),
                SizedBox(height: 16),
                AuthStepRow(
                  number: '1',
                  color: DashColors.orange,
                  text: 'Revisa tu bandeja de entrada',
                ),
                SizedBox(height: 12),
                AuthStepRow(
                  number: '2',
                  color: DashColors.orange,
                  text: 'Haz clic en el enlace del correo',
                ),
                SizedBox(height: 12),
                AuthStepRow(
                  number: '3',
                  color: DashColors.orange,
                  text: 'Regresa aquí y presiona "Ya verifiqué"',
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // Botón: Ya verifiqué
          DashButton(
            label: 'Ya verifiqué mi email',
            height: 54,
            fontSize: 19,
            loading: _isCheckingVerification,
            onPressed: _checkEmailVerified,
          ),
          const SizedBox(height: 12),

          // Botón: Reenviar email
          DashButton(
            label: _isSendingEmail
                ? 'Enviando...'
                : 'Reenviar email de verificación',
            kind: DashButtonKind.secondary,
            height: 50,
            fontSize: 14,
            onPressed: _isSendingEmail ? null : _sendVerificationEmail,
          ),
          const SizedBox(height: 8),

          // Link: Cerrar sesión
          Center(
            child: AuthLink(
              'Cerrar sesión',
              color: Colors.white.withValues(alpha: 0.55),
              onTap: () async {
                await _auth.signOut();
                if (context.mounted) {
                  Navigator.pushReplacementNamed(context, '/login');
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
