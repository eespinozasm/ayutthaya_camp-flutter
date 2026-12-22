import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'auth_widgets.dart';

/// Modelo simple para School.
class School {
  final String id;
  final String name;

  const School({required this.id, required this.name});

  factory School.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return School(id: doc.id, name: data['name'] ?? data['nombre'] ?? '');
  }

  /// Texto que se muestra en la lista (el id si la escuela no tiene nombre).
  String get displayName => name.isEmpty ? id : name;
}

/// Selector de escuela del registro, con el mismo aspecto que los campos de
/// texto. Cubre los cuatro estados: cargando, error (con reintentar), sin
/// escuelas (con crear de ejemplo) y lista.
class AuthSchoolSelector extends StatelessWidget {
  final bool loading;
  final String? error;
  final List<School> schools;
  final School? selected;

  /// Deshabilita la selección (formulario ocupado).
  final bool busy;
  final ValueChanged<School?> onChanged;
  final VoidCallback onRetry;
  final VoidCallback onCreateDemo;

  const AuthSchoolSelector({
    super.key,
    required this.loading,
    required this.error,
    required this.schools,
    required this.selected,
    required this.busy,
    required this.onChanged,
    required this.onRetry,
    required this.onCreateDemo,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return _Shell(
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                color: DashColors.orange,
                strokeWidth: 2,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Cargando escuelas...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ),
          ],
        ),
      );
    }

    if (error != null) {
      return _Shell(
        tint: DashColors.red,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Color(0xFFF87171),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    error!,
                    style: const TextStyle(
                      color: Color(0xFFF87171),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DashButton(
              label: 'Reintentar',
              icon: Icons.refresh,
              kind: DashButtonKind.danger,
              height: 42,
              fontSize: 16,
              onPressed: onRetry,
            ),
          ],
        ),
      );
    }

    if (schools.isEmpty) {
      return _Shell(
        tint: DashColors.orangeSoft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: DashColors.orangeSoft,
                  size: 20,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No hay escuelas disponibles',
                    style: TextStyle(
                      color: DashColors.orangeSoft,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Necesitas crear escuelas en Firestore primero.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 10),
            _InlineAction(
              label: 'Crear escuelas de ejemplo',
              icon: Icons.add,
              onTap: onCreateDemo,
            ),
          ],
        ),
      );
    }

    return DropdownButtonFormField<School>(
      initialValue: selected,
      isExpanded: true,
      dropdownColor: const Color(0xFF1F1F1F),
      borderRadius: BorderRadius.circular(16),
      icon: Icon(
        Icons.keyboard_arrow_down_rounded,
        color: Colors.white.withValues(alpha: 0.5),
      ),
      style: Theme.of(
        context,
      ).textTheme.bodyLarge?.copyWith(color: Colors.white, fontSize: 16),
      items: [
        for (final e in schools)
          DropdownMenuItem<School>(
            value: e,
            child: Text(
              e.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: busy ? null : onChanged,
      decoration: authFieldDecoration(
        label: 'Escuela',
        hint: 'Selecciona tu escuela',
      ),
      validator: (v) => v == null ? 'Selecciona una escuela' : null,
    );
  }
}

/// Caja con la etiqueta "ESCUELA" arriba, como un campo de texto.
class _Shell extends StatelessWidget {
  final Widget child;
  final Color? tint;

  const _Shell({required this.child, this.tint});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
      decoration: BoxDecoration(
        color: tint == null
            ? Colors.white.withValues(alpha: 0.04)
            : tint!.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tint == null ? DashColors.line : tint!.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'ESCUELA',
            style: dashDisplay(
              size: 14,
              weight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.55),
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

/// Botón de texto que puede pasar a dos líneas: para etiquetas largas dentro
/// de una caja angosta (a diferencia de `DashButton`, que recorta a una línea).
class _InlineAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _InlineAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = Colors.white.withValues(alpha: 0.88);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.16),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: dashDisplay(
                  size: 15,
                  color: color,
                  letterSpacing: 1.8,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
