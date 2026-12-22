// lib/features/auth/presentation/pages/beta_signup_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/utils/validators.dart';
import '../widgets/auth_logic.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_sheets.dart';
import '../widgets/auth_widgets.dart';

/// Página pública de inscripción a la beta de Android.
///
/// El correo se registra como tester del grupo "beta" en Firebase
/// App Distribution mediante la Cloud Function `joinBeta`; el tester
/// recibe automáticamente un correo con el link de descarga de la app.
class BetaSignupPage extends StatefulWidget {
  /// Llamada a la Cloud Function `joinBeta` (por defecto la real): recibe el
  /// correo normalizado y devuelve `result.data`. Solo se inyecta en tests.
  @visibleForTesting
  final Future<Map<String, dynamic>> Function(String email)? joinBeta;

  const BetaSignupPage({super.key, this.joinBeta});

  @override
  State<BetaSignupPage> createState() => _BetaSignupPageState();
}

class _BetaSignupPageState extends State<BetaSignupPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  bool _done = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _callJoinBeta(String email) async {
    final override = widget.joinBeta;
    if (override != null) return override(email);
    final callable = FirebaseFunctions.instance.httpsCallable('joinBeta');
    final result = await callable.call<Map<String, dynamic>>({'email': email});
    return result.data;
  }

  Future<void> _onSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final email = Validators.normalizeEmail(_email.text);
      final data = await _callJoinBeta(email);

      final success = data['success'] as bool? ?? false;
      final message = data['message'] as String? ?? '';
      final inviteUrl = data['inviteUrl'] as String? ?? '';
      final groupUrl = data['groupUrl'] as String? ?? '';

      if (!mounted) return;

      if (success) {
        setState(() => _done = true);
        if (inviteUrl.isNotEmpty) {
          await showBetaInviteSheet(
            context,
            groupUrl: groupUrl,
            inviteUrl: inviteUrl,
          );
        } else {
          showAuthSnack(context, message, kind: AuthSnackKind.success);
        }
      } else {
        showAuthSnack(
          context,
          message.isEmpty ? 'No se pudo inscribir' : message,
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) showAuthSnack(context, betaErrorMessage(e.code));
    } catch (e) {
      if (mounted) {
        showAuthSnack(context, 'Error de conexión. Intenta nuevamente.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthBrandHeader(),
            const SizedBox(height: 26),
            AuthFadeIn(
              key: ValueKey(_done ? 'done' : 'signup'),
              child: _done ? _buildSuccessCard() : _buildSignupCard(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignupCard() {
    return AuthCard(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'INSCRIBIRME EN LA BETA',
            textAlign: TextAlign.center,
            style: dashDisplay(size: 28, letterSpacing: 1.4),
          ),
          const SizedBox(height: 10),
          const AuthSubtitle(
            'Déjanos tu correo y te enviaremos el link para descargar la app de Android.',
          ),
          const SizedBox(height: 18),
          DashTextField(
            controller: _email,
            label: 'Email',
            hint: 'tu@email.com',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            validator: Validators.validateEmail,
            onSubmitted: (_) => _loading ? null : _onSubmit(),
          ),
          const SizedBox(height: 16),
          DashButton(
            label: 'Inscribirme',
            height: 54,
            fontSize: 20,
            loading: _loading,
            onPressed: _onSubmit,
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessCard() {
    return const AuthCard(
      padding: EdgeInsets.fromLTRB(18, 24, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeroIcon(
            icon: Icons.mark_email_read_outlined,
            size: 76,
            success: true,
          ),
          SizedBox(height: 18),
          AuthTitle('¡Ya estás inscrito!', size: 30),
          SizedBox(height: 10),
          AuthSubtitle(
            'Copia el link de la beta y ábrelo en tu teléfono Android. '
            'Tu acceso se habilita dentro de las próximas 24 horas.',
          ),
        ],
      ),
    );
  }
}
