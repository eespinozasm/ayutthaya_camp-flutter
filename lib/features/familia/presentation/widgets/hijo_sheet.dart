import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../auth/presentation/widgets/sexo_selector.dart';
import '../../../schedules/models/publico_clase.dart';
import '../../models/hijo.dart';

/// Lo que devuelve la hoja al guardar.
class DatosHijo {
  final String nombre;
  final String apellido;
  final DateTime nacimiento;
  final SexoAlumno sexo;

  const DatosHijo({
    required this.nombre,
    required this.apellido,
    required this.nacimiento,
    required this.sexo,
  });
}

/// Hoja "Agregar hijo/a" (o "Editar" con [inicial]). Se cierra con los
/// [DatosHijo] validados; descartarla no cambia nada.
class HijoSheet extends StatefulWidget {
  final Hijo? inicial;

  /// Solo para tests: "hoy" para validar la edad.
  final DateTime Function()? ahora;

  const HijoSheet({super.key, this.inicial, this.ahora});

  @override
  State<HijoSheet> createState() => _HijoSheetState();
}

class _HijoSheetState extends State<HijoSheet> {
  late final _nombre = TextEditingController(text: widget.inicial?.nombre);
  late final _apellido = TextEditingController(text: widget.inicial?.apellido);
  late DateTime? _nacimiento = widget.inicial?.birthDate;
  late SexoAlumno? _sexo = widget.inicial?.sexo;
  String? _error;

  DateTime get _hoy => (widget.ahora ?? DateTime.now)();

  @override
  void dispose() {
    _nombre.dispose();
    _apellido.dispose();
    super.dispose();
  }

  Future<void> _elegirNacimiento() async {
    final hoy = _hoy;
    final picked = await showDatePicker(
      context: context,
      initialDate: _nacimiento ?? DateTime(hoy.year - 8, hoy.month, hoy.day),
      firstDate: DateTime(hoy.year - 18, hoy.month, hoy.day + 1),
      lastDate: hoy,
      locale: const Locale('es', 'ES'),
      helpText: 'Fecha de nacimiento',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: DashColors.orange,
            onPrimary: Colors.white,
            surface: Color(0xFF2A2A2A),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _nacimiento = picked;
        _error = null;
      });
    }
  }

  void _guardar() {
    final error = validarDatosHijo(
      nombre: _nombre.text,
      nacimiento: _nacimiento,
      sexo: _sexo,
      hoy: _hoy,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(
      DatosHijo(
        nombre: _nombre.text.trim(),
        apellido: _apellido.text.trim(),
        nacimiento: _nacimiento!,
        sexo: _sexo!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.inicial != null;
    final nacimiento = _nacimiento;
    final nombre = _nombre.text.trim();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          editando ? 'EDITAR HIJO/A' : 'AGREGAR HIJO/A',
          maxLines: 1,
          style: dashDisplay(size: 28, letterSpacing: 0.6),
        ),
        const SizedBox(height: 4),
        Text(
          'Lo agendas tú, con tu cuenta',
          style: TextStyle(color: DashColors.muted, fontSize: 14),
        ),
        const SizedBox(height: 18),
        DashTextField(
          controller: _nombre,
          label: 'Nombre',
          hint: 'Nombre',
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _error = null),
        ),
        const SizedBox(height: 12),
        DashTextField(
          controller: _apellido,
          label: 'Apellido',
          hint: 'Apellido',
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 12),
        _CampoFecha(
          valor: nacimiento == null
              ? null
              : DateFormat('dd/MM/yyyy').format(nacimiento),
          onTap: _elegirNacimiento,
        ),
        const SizedBox(height: 6),
        Text(
          'Solo para calcular la edad y ubicarlo en el grupo que corresponde.',
          style: TextStyle(color: DashColors.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        SexoSelector(
          etiqueta: '¿CÓMO SE REPRESENTA?',
          value: _sexo,
          onChanged: (v) => setState(() {
            _sexo = v;
            _error = null;
          }),
        ),
        const SizedBox(height: 14),
        _Nota(
          texto:
              '${nombre.isEmpty ? 'Tu hijo/a' : nombre} verá solo las clases '
              'de niños. Las reservas y la confirmación de asistencia salen '
              'desde tu teléfono.',
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: const TextStyle(
              color: Color(0xFFF87171),
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 18),
        DashButton(label: 'Guardar', onPressed: _guardar),
      ],
    );
  }
}

class _CampoFecha extends StatelessWidget {
  final String? valor;
  final VoidCallback onTap;

  const _CampoFecha({required this.valor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DashLabel('FECHA DE NACIMIENTO'),
        const SizedBox(height: 7),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DashColors.line),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      valor ?? 'Elegir fecha',
                      style: TextStyle(
                        color: valor == null ? DashColors.muted : Colors.white,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: DashColors.orange,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Nota extends StatelessWidget {
  final String texto;

  const _Nota({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DashColors.orange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DashColors.orange.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: DashColors.orange,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
