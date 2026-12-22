import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_perfil_common.dart';

import '../../models/announcement.dart';
import 'admin_ann_logic.dart';
import 'announcements_banner.dart';

/// Selector de tipo de anuncio: una tarjeta con icono por tipo publicable, con
/// el color del tipo.
class AdminAnnTypeSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const AdminAnnTypeSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < announcementSelectableTypes.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _TypeTile(
              style: announcementSelectableTypes[i],
              selected: announcementSelectableTypes[i].value == value,
              onTap: () => onChanged(announcementSelectableTypes[i].value),
            ),
          ),
        ],
      ],
    );
  }
}

class _TypeTile extends StatelessWidget {
  final AnnouncementTypeStyle style;
  final bool selected;
  final VoidCallback onTap;

  const _TypeTile({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: style.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? style.color.withValues(alpha: 0.14)
                : DashColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? style.color : DashColors.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                style.icon,
                size: 20,
                color: selected ? style.color : DashColors.muted,
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  style.label.toUpperCase(),
                  maxLines: 1,
                  style: dashDisplay(
                    size: 14,
                    weight: FontWeight.w700,
                    color: selected ? Colors.white : DashColors.muted,
                    letterSpacing: 1.6,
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

/// Vista previa en vivo ("Así lo verán"): el mismo estilo del banner del
/// alumno. Mientras el formulario está vacío muestra un texto de ejemplo
/// atenuado.
class AdminAnnPreview extends StatelessWidget {
  final String type;
  final String title;
  final String message;

  const AdminAnnPreview({
    super.key,
    required this.type,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final t = title.trim();
    final m = message.trim();
    final vacio = t.isEmpty && m.isEmpty;
    return Opacity(
      opacity: vacio ? 0.5 : 1,
      child: AnnouncementCardView(
        type: type,
        title: t.isEmpty ? 'Título del anuncio' : t,
        message: m.isEmpty ? 'Aquí aparecerá tu mensaje.' : m,
      ),
    );
  }
}

/// Fila del historial: barra de color por tipo, título, autor y fecha, chip
/// Activo/Inactivo y, si está activo, la acción de desactivar.
class AdminAnnHistoryCard extends StatelessWidget {
  final Announcement announcement;
  final VoidCallback? onDeactivate;

  const AdminAnnHistoryCard({
    super.key,
    required this.announcement,
    this.onDeactivate,
  });

  @override
  Widget build(BuildContext context) {
    final a = announcement;
    final style = announcementTypeStyle(a.type);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: DashColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: DashColors.line),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                key: const ValueKey('admin_ann_color_bar'),
                width: 4,
                color: style.color,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 6, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Opacity(
                      opacity: a.active ? 1 : 0.6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          if (a.message.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              a.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: DashColors.muted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            adminAnnAutorFecha(a),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (a.active) ...[
                    const AdminChip.green('Activo'),
                    if (onDeactivate != null)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Desactivar',
                        icon: const Icon(
                          Icons.visibility_off_outlined,
                          color: DashColors.orange,
                          size: 22,
                        ),
                        onPressed: onDeactivate,
                      )
                    else
                      const SizedBox(width: 8),
                  ] else ...[
                    const AdminChip.gray('Inactivo'),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
