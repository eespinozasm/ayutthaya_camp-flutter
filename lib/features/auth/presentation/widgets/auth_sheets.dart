import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

/// Hojas inferiores de las pantallas de acceso (reemplazan a los AlertDialog).

/// Encabezado de hoja: icono en un recuadro tintado + título en display.
class _SheetHeader extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;

  const _SheetHeader({
    required this.icon,
    required this.color,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: color, size: 26),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: dashDisplay(size: 28, letterSpacing: 1, height: 1.05),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Correo no verificado
// ---------------------------------------------------------------------------

/// Contenido de la hoja "Verifica tu correo": se muestra cuando un alumno
/// intenta ingresar sin haber verificado su email.
class EmailNotVerifiedSheet extends StatefulWidget {
  final String email;
  final Future<void> Function() onResend;

  const EmailNotVerifiedSheet({
    super.key,
    required this.email,
    required this.onResend,
  });

  @override
  State<EmailNotVerifiedSheet> createState() => _EmailNotVerifiedSheetState();
}

class _EmailNotVerifiedSheetState extends State<EmailNotVerifiedSheet> {
  bool _busy = false;

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await widget.onResend();
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetHeader(
          icon: Icons.warning_amber_rounded,
          color: DashColors.orange,
          title: 'Verifica tu correo',
        ),
        const SizedBox(height: 16),
        Text(
          'Tu cuenta "${widget.email}" aún no está verificada.\n\nRevisa tu bandeja de entrada y spam. Puedes reenviar el correo de verificación si no lo encuentras.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 15,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 22),
        DashButton(
          label: 'Reenviar verificación',
          loading: _busy,
          onPressed: _resend,
        ),
        const SizedBox(height: 10),
        DashButton(
          label: 'Cerrar',
          kind: DashButtonKind.secondary,
          onPressed: _busy ? null : () => Navigator.pop(context),
        ),
      ],
    );
  }
}

/// Abre la hoja de correo no verificado.
Future<void> showEmailNotVerifiedSheet(
  BuildContext context, {
  required String email,
  required Future<void> Function() onResend,
}) {
  return showDashSheet<void>(
    context,
    builder: (_) => EmailNotVerifiedSheet(email: email, onResend: onResend),
  );
}

// ---------------------------------------------------------------------------
// Invitación a la beta
// ---------------------------------------------------------------------------

/// Contenido de la hoja con los pasos para unirse a la beta: URLs de solo
/// lectura con botones que únicamente copian el link al portapapeles.
class BetaInviteSheet extends StatelessWidget {
  final String groupUrl;
  final String inviteUrl;

  const BetaInviteSheet({
    super.key,
    required this.groupUrl,
    required this.inviteUrl,
  });

  @override
  Widget build(BuildContext context) {
    final twoSteps = groupUrl.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetHeader(
          icon: Icons.android,
          color: DashColors.green,
          title: '¡Ya estás inscrito!',
        ),
        const SizedBox(height: 16),
        Text(
          twoSteps
              ? 'Sigue estos 2 pasos desde tu teléfono Android:'
              : 'Copia este link y ábrelo en tu teléfono Android para '
                    'unirte a la beta e instalar la app desde Play Store.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 14.5,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        if (twoSteps) ...[
          BetaStepLink(step: '1. Únete al grupo de testers', url: groupUrl),
          const SizedBox(height: 16),
          BetaStepLink(
            step: '2. Acepta la beta e instala desde Play Store',
            url: inviteUrl,
          ),
        ] else
          BetaStepLink(step: 'Link de la beta', url: inviteUrl),
        const SizedBox(height: 22),
        DashButton(
          label: 'Cerrar',
          kind: DashButtonKind.secondary,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

/// Abre la hoja de invitación a la beta.
Future<void> showBetaInviteSheet(
  BuildContext context, {
  required String groupUrl,
  required String inviteUrl,
}) {
  return showDashSheet<void>(
    context,
    builder: (_) => BetaInviteSheet(groupUrl: groupUrl, inviteUrl: inviteUrl),
  );
}

/// Título de paso + URL de solo lectura + botón copiar.
class BetaStepLink extends StatefulWidget {
  final String step;
  final String url;

  const BetaStepLink({super.key, required this.step, required this.url});

  @override
  State<BetaStepLink> createState() => _BetaStepLinkState();
}

class _BetaStepLinkState extends State<BetaStepLink> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.url));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.step,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: DashColors.orange,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DashColors.line),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  widget.url,
                  style: const TextStyle(
                    color: DashColors.orangeSoft,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: _copy,
                tooltip: _copied ? 'Copiado' : 'Copiar link',
                icon: Icon(
                  _copied ? Icons.check : Icons.copy,
                  size: 20,
                  color: _copied ? DashColors.green : DashColors.orange,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
