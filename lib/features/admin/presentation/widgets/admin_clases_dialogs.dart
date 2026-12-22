import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/utils/validators.dart';

/// Diálogos de Gestión de Clases con el estilo del rediseño. Los textos y
/// las reglas (validación del motivo, confirmaciones) son los de siempre.

ShapeBorder get _formaDialogo => RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(22),
  side: BorderSide(color: DashColors.line),
);

TextStyle get _tituloDialogo =>
    dashDisplay(size: 22, weight: FontWeight.w800, letterSpacing: 0.4);

const _cuerpoDialogo = TextStyle(
  color: Colors.white70,
  fontSize: 14,
  height: 1.35,
);

ButtonStyle _botonPrimario(Color color) => ElevatedButton.styleFrom(
  backgroundColor: color,
  foregroundColor: Colors.white,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
);

/// Pide el motivo (opcional) y confirma la suspensión. Devuelve el texto del
/// motivo (puede ser vacío) o null si se canceló.
Future<String?> showAdminSuspenderDialog(
  BuildContext context, {
  required String hora,
  required String fecha,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _SuspenderDialog(hora: hora, fecha: fecha),
  );
}

class _SuspenderDialog extends StatefulWidget {
  final String hora;
  final String fecha;

  const _SuspenderDialog({required this.hora, required this.fecha});

  @override
  State<_SuspenderDialog> createState() => _SuspenderDialogState();
}

class _SuspenderDialogState extends State<_SuspenderDialog> {
  final _motivo = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: DashColors.surface,
      shape: _formaDialogo,
      title: Row(
        children: [
          const Icon(Icons.event_busy, color: DashColors.red),
          const SizedBox(width: 12),
          Expanded(child: Text('Suspender clase', style: _tituloDialogo)),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Se suspenderá la clase de las ${widget.hora} '
              'solo para el ${widget.fecha}.\n\n'
              'Nadie podrá agendar ni hacer check-in QR en este horario esa fecha. '
              'Las reservas ya existentes no se modifican.',
              style: _cuerpoDialogo,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _motivo,
              maxLength: Validators.overrideReasonMaxLength,
              style: const TextStyle(color: Colors.white),
              validator: Validators.validateOverrideReason,
              decoration: InputDecoration(
                labelText: 'Motivo (opcional)',
                hintText: 'Ej: Pelea / evento',
                labelStyle: const TextStyle(color: Colors.white60),
                hintStyle: const TextStyle(color: Colors.white30),
                counterStyle: const TextStyle(color: Colors.white38),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white24),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: DashColors.orange),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: Colors.white70),
          ),
        ),
        ElevatedButton.icon(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _motivo.text);
            }
          },
          style: _botonPrimario(DashColors.red),
          icon: const Icon(Icons.event_busy, size: 18),
          label: const Text('Suspender'),
        ),
      ],
    );
  }
}

/// Confirma la rehabilitación del horario en la fecha seleccionada.
Future<bool> showAdminRehabilitarDialog(
  BuildContext context, {
  required String hora,
  required String fecha,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: DashColors.surface,
      shape: _formaDialogo,
      title: Text('Rehabilitar clase', style: _tituloDialogo),
      content: Text(
        'La clase de las $hora volverá a estar '
        'disponible para agendar el $fecha.',
        style: _cuerpoDialogo,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: Colors.white70),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: _botonPrimario(DashColors.green),
          child: const Text('Rehabilitar'),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Confirma marcar como asistidos a todos los alumnos sin decisión. La
/// acción es definitiva.
Future<bool> showAdminConfirmarTodosDialog(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: DashColors.surface,
      shape: _formaDialogo,
      title: Text('¿Confirmar a todos?', style: _tituloDialogo),
      content: const Text(
        'Todos los alumnos sin decisión quedarán '
        'como asistidos. Esta acción no se puede '
        'deshacer.',
        style: _cuerpoDialogo,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: Colors.white70),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text(
            'Confirmar todos',
            style: TextStyle(color: DashColors.green),
          ),
        ),
      ],
    ),
  );
  return ok == true;
}
