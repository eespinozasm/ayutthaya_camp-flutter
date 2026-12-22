import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/announcement.dart';
import '../viewmodels/announcement_viewmodel.dart';
import 'admin_ann_logic.dart';

/// Banner de anuncios activos en el inicio del alumno. Cada anuncio puede
/// descartarse; el descarte se guarda por dispositivo (SharedPreferences).
class AnnouncementsBanner extends StatefulWidget {
  const AnnouncementsBanner({super.key});

  @override
  State<AnnouncementsBanner> createState() => _AnnouncementsBannerState();
}

class _AnnouncementsBannerState extends State<AnnouncementsBanner> {
  static const _prefsKey = 'dismissed_announcement_ids';
  Set<String> _dismissed = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadDismissed();
  }

  Future<void> _loadDismissed() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _dismissed = (prefs.getStringList(_prefsKey) ?? []).toSet();
      _loaded = true;
    });
  }

  Future<void> _dismiss(String id) async {
    setState(() => _dismissed.add(id));
    final prefs = await SharedPreferences.getInstance();
    // Mantener acotada la lista (los anuncios viejos dejan de mostrarse solos)
    await prefs.setStringList(_prefsKey, _dismissed.take(50).toList());
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();

    final vm = context.read<AnnouncementViewModel>();
    return StreamBuilder<List<Announcement>>(
      stream: vm.activeAnnouncements,
      builder: (context, snap) {
        final visibles = (snap.data ?? [])
            .where((a) => a.id != null && !_dismissed.contains(a.id))
            .toList();
        if (visibles.isEmpty) return const SizedBox.shrink();

        return Column(
          children: [
            for (final a in visibles) ...[
              AnnouncementCardView(
                title: a.title,
                message: a.message,
                type: a.type,
                onDismiss: () => _dismiss(a.id!),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

/// Tarjeta de un anuncio: tinte y borde del color del tipo, icono a la
/// izquierda y, si [onDismiss] no es null, un botón para descartarlo. La usan
/// el banner del alumno y la vista previa del formulario del admin.
class AnnouncementCardView extends StatelessWidget {
  final String title;
  final String message;
  final String type;
  final VoidCallback? onDismiss;

  const AnnouncementCardView({
    super.key,
    required this.title,
    required this.message,
    required this.type,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final style = announcementTypeStyle(type);
    final color = style.color;
    return Container(
      padding: EdgeInsets.fromLTRB(14, 12, onDismiss == null ? 14 : 4, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(style.icon, color: color, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.close,
                color: Colors.white.withValues(alpha: 0.5),
                size: 20,
              ),
              onPressed: onDismiss,
              tooltip: 'Descartar',
            ),
        ],
      ),
    );
  }
}
