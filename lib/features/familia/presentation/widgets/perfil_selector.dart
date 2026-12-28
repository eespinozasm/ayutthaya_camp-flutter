import 'package:flutter/material.dart';

import '../../../../core/ui/dash_style.dart';
import '../../models/hijo.dart';

/// Una opción del selector: el apoderado ("YO") o uno de sus hijos.
class PerfilOpcion {
  final String id;
  final String etiqueta;
  final String iniciales;
  final Color color;

  const PerfilOpcion({
    required this.id,
    required this.etiqueta,
    required this.iniciales,
    required this.color,
  });
}

const _coloresHijos = [
  Color(0xFF14B8A6),
  Color(0xFFEC4899),
  Color(0xFF8B5CF6),
  Color(0xFF3B82F6),
  Color(0xFFEAB308),
];

/// "YO" primero, después cada hijo con un color propio.
List<PerfilOpcion> opcionesDePerfil({
  required String uid,
  required String nombrePropio,
  required List<Hijo> hijos,
}) {
  return [
    PerfilOpcion(
      id: uid,
      etiqueta: 'YO',
      iniciales: _inicialesDe(nombrePropio),
      color: DashColors.orange,
    ),
    for (final (i, h) in hijos.indexed)
      PerfilOpcion(
        id: h.id,
        etiqueta: h.nombre.toUpperCase(),
        iniciales: h.iniciales,
        color: _coloresHijos[i % _coloresHijos.length],
      ),
  ];
}

String _inicialesDe(String nombre) {
  final partes = nombre
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (partes.isEmpty) return '';
  if (partes.length == 1) return partes.first.substring(0, 1).toUpperCase();
  return (partes[0].substring(0, 1) + partes[1].substring(0, 1)).toUpperCase();
}

/// Fila de chips (avatar + nombre) para elegir por quién opera la app.
/// Solo tiene sentido cuando el apoderado tiene al menos un hijo.
class PerfilSelector extends StatelessWidget {
  final List<PerfilOpcion> opciones;
  final String? activoId;
  final ValueChanged<String> onSelect;
  final EdgeInsets padding;

  const PerfilSelector({
    super.key,
    required this.opciones,
    required this.activoId,
    required this.onSelect,
    this.padding = const EdgeInsets.fromLTRB(18, 4, 18, 10),
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (final (i, o) in opciones.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            _Chip(
              opcion: o,
              activo: o.id == activoId,
              onTap: () => onSelect(o.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final PerfilOpcion opcion;
  final bool activo;
  final VoidCallback onTap;

  const _Chip({
    required this.opcion,
    required this.activo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = opcion.color;
    return Semantics(
      button: true,
      selected: activo,
      label: 'Perfil ${opcion.etiqueta}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
          decoration: BoxDecoration(
            color: activo
                ? color.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: activo
                  ? color.withValues(alpha: 0.7)
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: activo ? color : color.withValues(alpha: 0.25),
                ),
                child: Text(
                  opcion.iniciales,
                  style: dashDisplay(
                    size: 12,
                    color: activo ? Colors.white : color,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Text(
                opcion.etiqueta,
                style: dashDisplay(
                  size: 14,
                  color: activo
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.6),
                  letterSpacing: 1.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
