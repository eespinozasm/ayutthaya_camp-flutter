import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../models/announcement.dart';
import '../viewmodels/announcement_viewmodel.dart';

class AdminAnnouncementsPage extends StatefulWidget {
  const AdminAnnouncementsPage({super.key});

  @override
  State<AdminAnnouncementsPage> createState() => _AdminAnnouncementsPageState();
}

class _AdminAnnouncementsPageState extends State<AdminAnnouncementsPage> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _message = TextEditingController();
  String _type = 'general';

  static const _types = [
    ('general', '📢 Aviso'),
    ('suspension', '🚫 Suspensión'),
    ('producto', '🛍️ Venta'),
  ];

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (!_formKey.currentState!.validate()) return;
    final vm = context.read<AnnouncementViewModel>();
    final user = context.read<AuthViewModel>().currentUser;

    final ok = await vm.publish(
      title: _title.text,
      message: _message.text,
      type: _type,
      createdBy: user?.uid ?? '',
      authorName: user?.displayName ?? user?.email ?? 'Admin',
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Anuncio publicado y enviado a los alumnos'
              : vm.error ?? 'Error al publicar',
        ),
        backgroundColor: ok ? const Color(0xFF10B981) : const Color(0xFFEF4444),
      ),
    );
    if (ok) {
      _title.clear();
      _message.clear();
      setState(() => _type = 'general');
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AnnouncementViewModel>();

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(
        title: const Text('Anuncios'),
        backgroundColor: const Color(0xFF1A1A1A),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Nuevo anuncio',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final (value, label) in _types)
                              ChoiceChip(
                                label: Text(label),
                                selected: _type == value,
                                selectedColor: const Color(
                                  0xFFFF6A00,
                                ).withValues(alpha: 0.3),
                                labelStyle: const TextStyle(
                                  color: Colors.white,
                                ),
                                backgroundColor: const Color(0xFF1A1A1A),
                                onSelected: (_) =>
                                    setState(() => _type = value),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _title,
                          maxLength: 60,
                          style: const TextStyle(color: Colors.white),
                          decoration: _inputDecoration('Título'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Ingresa un título'
                              : null,
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _message,
                          maxLines: 4,
                          maxLength: 300,
                          style: const TextStyle(color: Colors.white),
                          decoration: _inputDecoration('Mensaje'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Ingresa el mensaje'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: vm.isPublishing ? null : _publish,
                          icon: vm.isPublishing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.campaign),
                          label: const Text(
                            'Publicar y notificar a los alumnos',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF6A00),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Historial',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  StreamBuilder<List<Announcement>>(
                    stream: vm.allAnnouncements,
                    builder: (context, snap) {
                      if (!snap.hasData) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }
                      final items = snap.data!;
                      if (items.isEmpty) {
                        return const Text(
                          'Aún no hay anuncios.',
                          style: TextStyle(color: Colors.white54),
                        );
                      }
                      return Column(
                        children: [
                          for (final a in items)
                            Card(
                              color: const Color(0xFF1A1A1A),
                              child: ListTile(
                                title: Text(
                                  a.title,
                                  style: TextStyle(
                                    color: a.active
                                        ? Colors.white
                                        : Colors.white38,
                                  ),
                                ),
                                subtitle: Text(
                                  '${a.message}\n${a.authorName}'
                                  '${a.createdAt != null ? ' · ${a.createdAt!.day}/${a.createdAt!.month}/${a.createdAt!.year}' : ''}',
                                  style: const TextStyle(color: Colors.white54),
                                ),
                                isThreeLine: true,
                                trailing: a.active
                                    ? IconButton(
                                        tooltip: 'Desactivar',
                                        icon: const Icon(
                                          Icons.visibility_off,
                                          color: Color(0xFFFF6A00),
                                        ),
                                        onPressed: () => vm.deactivate(a.id!),
                                      )
                                    : const Text(
                                        'Inactivo',
                                        style: TextStyle(color: Colors.white38),
                                      ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: Colors.white70),
    counterStyle: const TextStyle(color: Colors.white38),
    filled: true,
    fillColor: const Color(0xFF1A1A1A),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );
}
