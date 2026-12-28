import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import '../../../schedules/models/publico_clase.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/destino_tras_login.dart';
import '../widgets/sexo_selector.dart';
import 'login_page.dart';

/// Pide el sexo a las cuentas creadas antes de que fuera obligatorio.
///
/// Bloquea la entrada hasta responder (una sola vez); la única otra salida
/// es cerrar sesión. Misma mecánica que [ForcePasswordChangePage].
class CompletarSexoPage extends StatefulWidget {
  const CompletarSexoPage({super.key});

  @override
  State<CompletarSexoPage> createState() => _CompletarSexoPageState();
}

class _CompletarSexoPageState extends State<CompletarSexoPage> {
  final _formKey = GlobalKey<FormState>();
  SexoAlumno? _sexo;
  bool _saving = false;

  Future<void> _onSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final authVM = context.read<AuthViewModel>();
    try {
      await authVM.guardarSexo(_sexo!);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => destinoTrasLogin(authVM)),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      showAuthSnack(context, 'No se pudo guardar. Intenta de nuevo.');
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
    return PopScope(
      canPop: false, // Hay que responder antes de entrar
      child: AuthScaffold(
        maxWidth: 480,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 14),
              const AuthHeroIcon(icon: Icons.person_outline_rounded),
              const SizedBox(height: 22),
              const AuthTitle('Un dato más'),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: AuthSubtitle(
                  'Algunas clases son solo para mujeres (Muay Ying). '
                  'Dinos tu sexo para mostrarte las clases que puedes '
                  'agendar. Se pide una sola vez.',
                ),
              ),
              const SizedBox(height: 26),
              AuthCard(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SexoSelector(
                      value: _sexo,
                      enabled: !_saving,
                      onChanged: (v) => setState(() => _sexo = v),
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
