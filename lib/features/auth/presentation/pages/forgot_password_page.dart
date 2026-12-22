import 'package:flutter/material.dart';
import '../../../../core/services/auth_email_service.dart';
import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../widgets/auth_logic.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_widgets.dart';

/// Página para recuperación de contraseña.
class ForgotPasswordPage extends StatefulWidget {
  /// Envío del correo de recuperación (por defecto
  /// `AuthEmailService().sendPasswordResetEmail`). Solo se inyecta en tests.
  @visibleForTesting
  final Future<void> Function(String email)? sendResetEmail;

  const ForgotPasswordPage({super.key, this.sendResetEmail});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isSendingEmail = false;
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send(String email) =>
      (widget.sendResetEmail ?? AuthEmailService().sendPasswordResetEmail)(
        email,
      );

  /// Envía email de recuperación de contraseña
  Future<void> _sendResetEmail() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSendingEmail = true);

    try {
      await _send(_emailController.text.trim());

      if (mounted) {
        setState(() => _emailSent = true);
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

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      leading: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: DashRoundButton(
          icon: Icons.chevron_left_rounded,
          tooltip: 'Volver',
          onTap: _isSendingEmail ? null : () => Navigator.pop(context),
        ),
      ),
      // La key distinta reinicia el fundido al cambiar de vista (como antes,
      // cuando se reiniciaba la animación de entrada).
      child: AuthFadeIn(
        key: ValueKey(_emailSent ? 'success' : 'form'),
        child: _emailSent ? _buildSuccessView() : _buildFormView(),
      ),
    );
  }

  /// Vista del formulario
  Widget _buildFormView() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          const AuthHeroIcon(icon: Icons.mail_outline_rounded),
          const SizedBox(height: 22),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: AuthTitle('¿Olvidaste tu contraseña?'),
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: AuthSubtitle(
              'No te preocupes: te enviaremos las instrucciones para recuperarla.',
            ),
          ),
          const SizedBox(height: 26),

          // Card con formulario
          AuthCard(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DashTextField(
                  controller: _emailController,
                  label: 'Email',
                  hint: 'tu@email.com',
                  icon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  validator: validateResetEmail,
                  onSubmitted: (_) => _sendResetEmail(),
                ),
                const SizedBox(height: 14),
                DashButton(
                  label: 'Enviar instrucciones',
                  height: 54,
                  fontSize: 19,
                  loading: _isSendingEmail,
                  onPressed: _sendResetEmail,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Link regresar
          Center(
            child: AuthLink(
              'Volver a iniciar sesión',
              fontSize: 14,
              onTap: _isSendingEmail ? null : () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }

  /// Vista de éxito
  Widget _buildSuccessView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        const AuthHeroIcon(icon: Icons.mark_email_read_rounded, success: true),
        const SizedBox(height: 22),
        const AuthTitle('¡Email enviado!'),
        const SizedBox(height: 8),
        const AuthSubtitle('Revisa tu correo electrónico'),
        const SizedBox(height: 26),

        // Card con instrucciones
        AuthCard(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const DashLabel('Próximos pasos'),
              const SizedBox(height: 16),
              const AuthStepRow(
                number: '1',
                text: 'Revisa tu bandeja de entrada',
              ),
              const SizedBox(height: 12),
              const AuthStepRow(
                number: '2',
                text: 'Haz clic en el enlace del correo',
              ),
              const SizedBox(height: 12),
              const AuthStepRow(
                number: '3',
                text: 'Crea una nueva contraseña segura',
              ),
              const SizedBox(height: 12),
              const AuthStepRow(
                number: '4',
                text: 'Inicia sesión con tu nueva contraseña',
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DashColors.orangeSoft.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: DashColors.orangeSoft.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lightbulb_outline_rounded,
                      color: DashColors.orangeSoft,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Si no ves el email, revisa tu carpeta de spam.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // Botón regresar
        DashButton(
          label: 'Regresar al login',
          height: 54,
          fontSize: 19,
          onPressed: () => Navigator.pop(context),
        ),
        const SizedBox(height: 14),

        // Botón reenviar
        Center(
          child: Text(
            '¿No recibiste el email?',
            style: TextStyle(fontSize: 13, color: DashColors.muted),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: AuthOutlineButton(
            label: 'Reintentar',
            onPressed: () {
              setState(() {
                _emailSent = false;
              });
            },
          ),
        ),
      ],
    );
  }
}
