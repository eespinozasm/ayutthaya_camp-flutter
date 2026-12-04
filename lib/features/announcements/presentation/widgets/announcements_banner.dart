import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/announcement.dart';
import '../viewmodels/announcement_viewmodel.dart';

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

  static const _typeStyle = {
    'general': (Icons.campaign, Color(0xFFFF6A00)),
    'suspension': (Icons.event_busy, Color(0xFFEF4444)),
    'producto': (Icons.local_offer, Color(0xFF10B981)),
  };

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
              _AnnouncementCard(
                announcement: a,
                style: _typeStyle[a.type] ?? _typeStyle['general']!,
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

class _AnnouncementCard extends StatelessWidget {
  final Announcement announcement;
  final (IconData, Color) style;
  final VoidCallback onDismiss;

  const _AnnouncementCard({
    required this.announcement,
    required this.style,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, color) = style;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  announcement.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  announcement.message,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, color: Colors.white54, size: 20),
            onPressed: onDismiss,
            tooltip: 'Descartar',
          ),
        ],
      ),
    );
  }
}
