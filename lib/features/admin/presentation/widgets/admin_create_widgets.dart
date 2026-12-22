import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

import 'admin_create_logic.dart';

/// Banner informativo suave sobre la contraseña temporal.
class AdminCreateInfoBanner extends StatelessWidget {
  const AdminCreateInfoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: DashColors.orange.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DashColors.orange.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 24,
            color: DashColors.orange,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Se generará una contraseña temporal y el nuevo administrador '
              'deberá cambiarla en su primer inicio de sesión.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Selector de escuela con el mismo aspecto que `DashTextField` (etiqueta
/// siempre visible dentro del borde).
class AdminCreateSchoolField extends StatelessWidget {
  final List<AdminSchool> schools;
  final String? value;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  const AdminCreateSchoolField({
    super.key,
    required this.schools,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      dropdownColor: DashColors.surface,
      borderRadius: BorderRadius.circular(16),
      icon: Icon(
        Icons.expand_more_rounded,
        color: Colors.white.withValues(alpha: 0.5),
      ),
      // `style` reemplaza (no mezcla) al del tema: parte del titleMedium para
      // conservar la fuente de la app.
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(color: Colors.white, fontSize: 16),
      decoration: InputDecoration(
        labelText: 'ESCUELA',
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: dashDisplay(
          size: 14,
          weight: FontWeight.w700,
          color: Colors.white.withValues(alpha: 0.55),
          letterSpacing: 2,
        ),
        floatingLabelStyle: dashDisplay(
          size: 14,
          weight: FontWeight.w700,
          color: Colors.white.withValues(alpha: 0.6),
          letterSpacing: 2,
        ),
        errorStyle: const TextStyle(color: Color(0xFFF87171), fontSize: 12.5),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        contentPadding: const EdgeInsets.fromLTRB(16, 18, 12, 14),
        border: _border(DashColors.line),
        enabledBorder: _border(DashColors.line),
        disabledBorder: _border(DashColors.line),
        focusedBorder: _border(DashColors.orange.withValues(alpha: 0.8), 1.5),
        errorBorder: _border(DashColors.red.withValues(alpha: 0.7)),
        focusedErrorBorder: _border(DashColors.red, 1.5),
      ),
      items: [
        for (final s in schools)
          DropdownMenuItem(
            value: s.id,
            child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: enabled ? onChanged : null,
      validator: (v) => v == null ? 'Selecciona una escuela' : null,
    );
  }
}

/// Hoja inferior NO descartable con la cuenta creada y su contraseña
/// temporal. Se muestra una sola vez; se cierra con "Listo".
Future<void> showAdminCreatePasswordSheet(
  BuildContext context, {
  required String email,
  required String tempPassword,
}) {
  return showDashSheet<void>(
    context,
    isDismissible: false,
    builder: (ctx) => AdminCreatePasswordSheet(
      email: email,
      tempPassword: tempPassword,
      onDone: () => Navigator.pop(ctx),
    ),
  );
}

class AdminCreatePasswordSheet extends StatefulWidget {
  final String email;
  final String tempPassword;
  final VoidCallback onDone;

  const AdminCreatePasswordSheet({
    super.key,
    required this.email,
    required this.tempPassword,
    required this.onDone,
  });

  @override
  State<AdminCreatePasswordSheet> createState() =>
      _AdminCreatePasswordSheetState();
}

class _AdminCreatePasswordSheetState extends State<AdminCreatePasswordSheet> {
  bool _copiada = false;

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: widget.tempPassword));
    if (!mounted) return;
    setState(() => _copiada = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Contraseña copiada'),
        backgroundColor: Color(0xFF10B981),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // La contraseña no se vuelve a mostrar: solo "Listo" cierra la hoja.
      canPop: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DashColors.green.withValues(alpha: 0.16),
                border: Border.all(
                  color: DashColors.green.withValues(alpha: 0.5),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: DashColors.green.withValues(alpha: 0.3),
                    blurRadius: 40,
                  ),
                ],
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 34,
                color: Color(0xFF34D399),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'ADMINISTRADOR CREADO',
              maxLines: 1,
              style: dashDisplay(size: 28, letterSpacing: 0.8),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.email,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: DashColors.muted),
          ),
          const SizedBox(height: 16),
          Text(
            'Contraseña temporal · se muestra una sola vez',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: DashColors.muted),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            decoration: BoxDecoration(
              color: DashColors.bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: DashColors.orange.withValues(alpha: 0.55),
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    widget.tempPassword,
                    style: dashDisplay(
                      size: 30,
                      color: DashColors.orange,
                      letterSpacing: 2,
                      height: 1.15,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar',
                  icon: Icon(
                    _copiada ? Icons.check_rounded : Icons.copy_rounded,
                    color: _copiada
                        ? const Color(0xFF34D399)
                        : Colors.white.withValues(alpha: 0.6),
                  ),
                  onPressed: _copiar,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Cópiala y entrégasela de forma segura. En su primer inicio de '
            'sesión se le pedirá crear una contraseña propia.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: Colors.white.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 18),
          DashButton(label: 'Listo', height: 50, onPressed: widget.onDone),
        ],
      ),
    );
  }
}
