import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../schedules/models/publico_clase.dart';

/// Selector Peleadora / Peleador con una pregunta como etiqueta, texto de ayuda y validación
/// de formulario (obligatorio). Mismo aspecto que un DashTextField.
class SexoSelector extends StatelessWidget {
  final SexoAlumno? value;
  final ValueChanged<SexoAlumno> onChanged;
  final String? ayuda;
  final bool enabled;

  /// Pregunta sobre el control. Para un hijo: '¿CÓMO SE REPRESENTA?'.
  final String etiqueta;

  const SexoSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.ayuda,
    this.enabled = true,
    this.etiqueta = '¿CÓMO TE REPRESENTAS?',
  });

  static const _opciones = [SexoAlumno.mujer, SexoAlumno.hombre];

  @override
  Widget build(BuildContext context) {
    // Valida con el valor del propio FormField (actualizado en didChange),
    // no con [value]: dentro de un Form con autovalidación, la revalidación
    // corre antes de que este widget reciba el valor nuevo del padre.
    return FormField<SexoAlumno>(
      initialValue: value,
      validator: (v) => v == null ? 'Elige tu peleador' : null,
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              etiqueta,
              style: dashDisplay(
                size: 14,
                weight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.55),
                letterSpacing: 2,
              ),
            ),
          ),
          DashSegmented(
            labels: [for (final o in _opciones) o.etiqueta],
            index: value == null ? -1 : _opciones.indexOf(value!),
            margin: EdgeInsets.zero,
            onChanged: (i) {
              if (!enabled) return;
              state.didChange(_opciones[i]);
              onChanged(_opciones[i]);
            },
          ),
          if (ayuda != null)
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 6),
              child: Text(
                ayuda!,
                style: TextStyle(fontSize: 12.5, color: DashColors.muted),
              ),
            ),
          if (state.hasError)
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 6),
              child: Text(
                state.errorText!,
                style: const TextStyle(
                  color: Color(0xFFF87171),
                  fontSize: 12.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
