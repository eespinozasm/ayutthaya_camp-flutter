import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import 'admin_alumnos_logic.dart';

/// Colores por estado de alumno: tinte del avatar, texto del avatar, texto
/// del chip y punto del filtro. Visual de referencia:
/// mockups/admin_mejora.html (.sav, .sch, .fc i).
class AdminAlumnoStatusStyle {
  final String label;

  /// Color base (fondo del chip/avatar a baja opacidad y punto del filtro).
  final Color tint;

  /// Color del texto del chip.
  final Color chipText;

  /// Color de las iniciales del avatar.
  final Color avatarText;

  const AdminAlumnoStatusStyle({
    required this.label,
    required this.tint,
    required this.chipText,
    required this.avatarText,
  });

  static const registered = AdminAlumnoStatusStyle(
    label: 'REGISTRADO',
    tint: Color(0xFF60A5FA),
    chipText: Color(0xFF8EBBFF),
    avatarText: Color(0xFF9CC9FF),
  );

  static const active = AdminAlumnoStatusStyle(
    label: 'ACTIVO',
    tint: DashColors.green,
    chipText: Color(0xFF6EE7B7),
    avatarText: Color(0xFF6EE7B7),
  );

  static const pending = AdminAlumnoStatusStyle(
    label: 'PENDIENTE',
    tint: DashColors.amber,
    chipText: Color(0xFFFCD34D),
    avatarText: Color(0xFFFCD34D),
  );

  static const inactive = AdminAlumnoStatusStyle(
    label: 'INACTIVO',
    tint: Color(0xFF9CA3AF),
    chipText: Color(0xFFD1D5DB),
    avatarText: Color(0xFFD1D5DB),
  );

  static AdminAlumnoStatusStyle of(AlumnoStatus status) => switch (status) {
    AlumnoStatus.registered => registered,
    AlumnoStatus.active => active,
    AlumnoStatus.pending => pending,
    AlumnoStatus.inactive => inactive,
  };
}

/// Buscador redondeado (nombre o correo).
class AdminAlumnosSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final EdgeInsetsGeometry margin;

  const AdminAlumnosSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.margin = const EdgeInsets.fromLTRB(18, 14, 18, 0),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: DashColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: DashColors.line),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, size: 20, color: DashColors.muted),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const ValueKey('admin-alumnos-search'),
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                cursorColor: DashColors.orange,
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Buscar por nombre o correo',
                  hintStyle: TextStyle(fontSize: 15, color: DashColors.muted),
                  isCollapsed: true,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                if (value.text.isEmpty) return const SizedBox.shrink();
                return GestureDetector(
                  key: const ValueKey('admin-alumnos-search-clear'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    controller.clear();
                    onChanged('');
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: DashColors.muted,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila de chips de filtro con conteo, desplazable en horizontal.
class AdminAlumnosFilterBar extends StatelessWidget {
  final AlumnosCounts counts;
  final AlumnosFilter selected;
  final ValueChanged<AlumnosFilter> onSelected;
  final EdgeInsetsGeometry padding;

  const AdminAlumnosFilterBar({
    super.key,
    required this.counts,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.fromLTRB(18, 12, 18, 0),
  });

  static Color? _dotOf(AlumnosFilter filter) => switch (filter) {
    AlumnosFilter.todos => null,
    AlumnosFilter.activos => AdminAlumnoStatusStyle.active.tint,
    AlumnosFilter.sinMembresia => AdminAlumnoStatusStyle.registered.tint,
    AlumnosFilter.pendientes => AdminAlumnoStatusStyle.pending.tint,
    AlumnosFilter.inactivos => AdminAlumnoStatusStyle.inactive.tint,
  };

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (final filter in AlumnosFilter.values) ...[
            if (filter != AlumnosFilter.values.first) const SizedBox(width: 8),
            DashFilterChip(
              key: ValueKey('admin-alumnos-filter-${filter.name}'),
              label: filter.label,
              count: counts.of(filter),
              dot: _dotOf(filter),
              selected: filter == selected,
              onTap: () => onSelected(filter),
            ),
          ],
        ],
      ),
    );
  }
}

/// Fila densa de alumno: avatar con iniciales, nombre, correo, chip de
/// estado y fecha. Tocar la fila abre el historial; los pendientes además
/// ofrecen "Ver pago".
class AdminAlumnoRow extends StatelessWidget {
  final AlumnoItem item;
  final VoidCallback onTap;

  /// Solo para alumnos pendientes: abre el aviso para ir a Pagos.
  final VoidCallback? onVerPago;

  const AdminAlumnoRow({
    super.key,
    required this.item,
    required this.onTap,
    this.onVerPago,
  });

  /// Texto de fecha a la derecha según estado (null = sin fecha).
  static String? dateText(AlumnoItem item) {
    switch (item.status) {
      case AlumnoStatus.registered:
        final created = item.createdAt;
        return created == null ? null : alumnoShortDate(created);
      case AlumnoStatus.active:
        // Sin expirationDate = activo por acceso libre (sin membresía pagada)
        final exp = item.expirationDate;
        return exp == null
            ? 'Sin vencimiento'
            : 'Vence ${alumnoShortDate(exp)}';
      case AlumnoStatus.inactive:
        final exp = item.expirationDate;
        return exp == null ? 'Sin fecha' : 'Venció ${alumnoShortDate(exp)}';
      case AlumnoStatus.pending:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = AdminAlumnoStatusStyle.of(item.status);
    final date = dateText(item);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: DashColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: DashColors.line),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            child: Row(
              children: [
                _Avatar(initials: alumnoInitials(item.name), style: style),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.subtitulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: DashColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 124),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _StatusChip(style: style),
                      if (item.status == AlumnoStatus.pending &&
                          onVerPago != null) ...[
                        const SizedBox(height: 4),
                        _VerPagoButton(
                          key: ValueKey('admin-alumno-ver-pago-${item.id}'),
                          onTap: onVerPago!,
                        ),
                      ] else if (date != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          date,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: DashColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String initials;
  final AdminAlumnoStatusStyle style;

  const _Avatar({required this.initials, required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            style.tint.withValues(alpha: 0.28),
            style.tint.withValues(alpha: 0.10),
          ],
        ),
        border: Border.all(color: style.tint.withValues(alpha: 0.35)),
      ),
      child: Text(
        initials,
        style: dashDisplay(
          size: 18,
          color: style.avatarText,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final AdminAlumnoStatusStyle style;

  const _StatusChip({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: style.tint.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        style.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: dashDisplay(
          size: 12,
          color: style.chipText,
          letterSpacing: 1.7,
          height: 1.2,
        ),
      ),
    );
  }
}

class _VerPagoButton extends StatelessWidget {
  final VoidCallback onTap;

  const _VerPagoButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: DashColors.orange.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: DashColors.orange.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.payment_rounded,
                size: 13,
                color: DashColors.orangeSoft,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  'VER PAGO',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(
                    size: 12,
                    color: DashColors.orangeSoft,
                    letterSpacing: 1.2,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Estado vacío ("No hay alumnos" / "Sin resultados") dentro de la lista.
class AdminAlumnosEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const AdminAlumnosEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 56),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: DashColors.surface,
              border: Border.all(color: DashColors.line),
            ),
            child: Icon(icon, size: 28, color: DashColors.muted),
          ),
          const SizedBox(height: 16),
          Text(
            title.toUpperCase(),
            textAlign: TextAlign.center,
            style: dashDisplay(size: 22, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: DashColors.muted),
          ),
        ],
      ),
    );
  }
}
