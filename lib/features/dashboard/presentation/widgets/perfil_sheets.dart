import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import 'perfil_logic.dart';

/// Contenido de las hojas inferiores de Mi Perfil (se abren con
/// `showDashSheet`). Cada una resuelve con `Navigator.pop`.

const _rojoSuave = Color(0xFFF87171);

class _SheetTitle extends StatelessWidget {
  final String text;

  const _SheetTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          text.toUpperCase(),
          maxLines: 1,
          style: dashDisplay(size: 30, letterSpacing: 0.6),
        ),
      ),
    );
  }
}

/// "Cambiar contraseña": nueva contraseña y confirmación. [onSubmit] aplica
/// el cambio y devuelve el mensaje de error, o null si salió bien (entonces
/// la hoja se cierra con `true`). Si falla, la hoja queda abierta con el
/// mensaje para reintentar.
class PerfilPasswordSheet extends StatefulWidget {
  final Future<String?> Function(String nueva) onSubmit;

  const PerfilPasswordSheet({super.key, required this.onSubmit});

  @override
  State<PerfilPasswordSheet> createState() => _PerfilPasswordSheetState();
}

class _PerfilPasswordSheetState extends State<PerfilPasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nueva = TextEditingController();
  final _confirmar = TextEditingController();
  bool _ocultarNueva = true;
  bool _ocultarConfirmar = true;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _nueva.dispose();
    _confirmar.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_enviando) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    final error = await widget.onSubmit(_nueva.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _enviando = false;
      _error = error;
    });
  }

  Widget _ojo(bool oculto, VoidCallback onTap) => IconButton(
    onPressed: onTap,
    tooltip: oculto ? 'Mostrar contraseña' : 'Ocultar contraseña',
    icon: Icon(
      oculto ? Icons.visibility_rounded : Icons.visibility_off_rounded,
      size: 20,
      color: Colors.white.withValues(alpha: 0.5),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SheetTitle('Cambiar contraseña'),
          const SizedBox(height: 20),
          DashTextField(
            controller: _nueva,
            label: 'Nueva contraseña',
            obscureText: _ocultarNueva,
            textInputAction: TextInputAction.next,
            suffix: _ojo(
              _ocultarNueva,
              () => setState(() => _ocultarNueva = !_ocultarNueva),
            ),
            validator: validarPasswordNueva,
          ),
          const SizedBox(height: 14),
          DashTextField(
            controller: _confirmar,
            label: 'Confirmar contraseña',
            obscureText: _ocultarConfirmar,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _enviar(),
            suffix: _ojo(
              _ocultarConfirmar,
              () => setState(() => _ocultarConfirmar = !_ocultarConfirmar),
            ),
            validator: (v) => validarConfirmacionPassword(v, _nueva.text),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(
                color: _rojoSuave,
                fontSize: 13,
                height: 1.3,
              ),
            ),
          ],
          const SizedBox(height: 20),
          DashButton(
            label: 'Actualizar contraseña',
            onPressed: _enviar,
            loading: _enviando,
          ),
        ],
      ),
    );
  }
}

/// Editor de la dirección. Se cierra con el texto recortado (puede ser vacío
/// para borrar la dirección); descartar la hoja no cambia nada.
class PerfilAddressSheet extends StatefulWidget {
  final String initial;

  const PerfilAddressSheet({super.key, this.initial = ''});

  @override
  State<PerfilAddressSheet> createState() => _PerfilAddressSheetState();
}

class _PerfilAddressSheetState extends State<PerfilAddressSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _listo() => Navigator.of(context).pop(_controller.text.trim());

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('Dirección'),
        const SizedBox(height: 20),
        DashTextField(
          controller: _controller,
          focusNode: _focus,
          label: 'Dirección',
          hint: 'Calle, número y comuna',
          maxLines: 2,
          keyboardType: TextInputType.streetAddress,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 20),
        DashButton(label: 'Listo', onPressed: _listo),
      ],
    );
  }
}

/// Elegir de dónde viene la foto de perfil. Cierra con la [ImageSource].
class PerfilPhotoSourceSheet extends StatelessWidget {
  const PerfilPhotoSourceSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('Seleccionar foto'),
        const SizedBox(height: 16),
        _OpcionFoto(
          icono: Icons.photo_camera_rounded,
          texto: 'Cámara',
          onTap: () => Navigator.of(context).pop(ImageSource.camera),
        ),
        const SizedBox(height: 10),
        _OpcionFoto(
          icono: Icons.photo_library_rounded,
          texto: 'Galería',
          onTap: () => Navigator.of(context).pop(ImageSource.gallery),
        ),
      ],
    );
  }
}

class _OpcionFoto extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  const _OpcionFoto({
    required this.icono,
    required this.texto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return DashCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: DashColors.orange.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icono, size: 21, color: DashColors.orange),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: Colors.white.withValues(alpha: 0.3),
          ),
        ],
      ),
    );
  }
}

/// Confirmación de la eliminación de cuenta. Cierra con `true` si el alumno
/// pide el correo de confirmación y con `false` si cancela.
class PerfilDeleteSheet extends StatelessWidget {
  const PerfilDeleteSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('¿Eliminar tu cuenta?'),
        const SizedBox(height: 14),
        Text(
          'Esta acción es permanente: se borrarán tu perfil, tus clases '
          'agendadas, tu progreso y tu foto.\n\n'
          'Para confirmar, te enviaremos un correo con un enlace de '
          'eliminación (válido por 24 horas). Tu cuenta seguirá activa '
          'hasta que lo abras.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 14,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 22),
        DashButton(
          label: 'Enviar correo de confirmación',
          kind: DashButtonKind.danger,
          fontSize: 16,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: 10),
        DashButton(
          label: 'Cancelar',
          kind: DashButtonKind.secondary,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
