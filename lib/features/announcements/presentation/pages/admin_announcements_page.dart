import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_perfil_common.dart';
import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';

import '../../models/announcement.dart';
import '../viewmodels/announcement_viewmodel.dart';
import '../widgets/admin_ann_logic.dart';
import '../widgets/admin_ann_widgets.dart';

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

  late final Stream<List<Announcement>> _historial;

  @override
  void initState() {
    super.initState();
    _historial = context.read<AnnouncementViewModel>().allAnnouncements;
  }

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
      backgroundColor: DashColors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AdminPushedHeader(
                  title: 'Anuncios',
                  subtitle: 'Avisa a todos los alumnos',
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _form(vm),
                        const DashSectionHeader(
                          'Historial',
                          padding: EdgeInsets.fromLTRB(2, 24, 2, 10),
                        ),
                        _historyList(vm),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(AnnouncementViewModel vm) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminAnnTypeSelector(
            value: _type,
            onChanged: (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 14),
          DashTextField(
            controller: _title,
            label: 'Título',
            maxLength: annTitleMax,
            textInputAction: TextInputAction.next,
            validator: validateAnnouncementTitle,
          ),
          const SizedBox(height: 6),
          DashTextField(
            controller: _message,
            label: 'Mensaje',
            maxLines: 4,
            maxLength: annMessageMax,
            validator: validateAnnouncementMessage,
          ),
          const DashSectionHeader(
            'Así lo verán',
            padding: EdgeInsets.fromLTRB(2, 10, 2, 10),
          ),
          ListenableBuilder(
            listenable: Listenable.merge([_title, _message]),
            builder: (context, _) => AdminAnnPreview(
              type: _type,
              title: _title.text,
              message: _message.text,
            ),
          ),
          const SizedBox(height: 14),
          AdminFitButton(
            label: 'Publicar y notificar a los alumnos',
            icon: Icons.campaign,
            height: 54,
            fontSize: 18,
            loading: vm.isPublishing,
            onPressed: _publish,
          ),
        ],
      ),
    );
  }

  Widget _historyList(AnnouncementViewModel vm) {
    return StreamBuilder<List<Announcement>>(
      stream: _historial,
      builder: (context, snap) {
        if (snap.hasError) {
          return Text(
            'No se pudo cargar el historial.',
            style: TextStyle(color: DashColors.muted),
          );
        }
        if (!snap.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: DashColors.orange),
            ),
          );
        }
        final items = snap.data!;
        if (items.isEmpty) {
          return Text(
            'Aún no hay anuncios.',
            style: TextStyle(color: DashColors.muted),
          );
        }
        return Column(
          children: [
            for (final a in items)
              AdminAnnHistoryCard(
                announcement: a,
                onDeactivate: a.id == null ? null : () => vm.deactivate(a.id!),
              ),
          ],
        );
      },
    );
  }
}
