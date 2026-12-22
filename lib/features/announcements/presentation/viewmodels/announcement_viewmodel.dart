import 'package:flutter/foundation.dart';

import '../../models/announcement.dart';
import '../../services/announcement_service.dart';

class AnnouncementViewModel extends ChangeNotifier {
  final AnnouncementService _service;

  AnnouncementViewModel({AnnouncementService? service})
    : _service = service ?? AnnouncementService();

  bool isPublishing = false;
  String? error;

  Stream<List<Announcement>> get activeAnnouncements => _service.streamActive();

  Stream<List<Announcement>> get allAnnouncements => _service.streamAll();

  Future<bool> publish({
    required String title,
    required String message,
    required String type,
    required String createdBy,
    required String authorName,
  }) async {
    final t = title.trim();
    final m = message.trim();
    if (t.isEmpty || m.isEmpty) {
      error = 'El título y el mensaje son obligatorios';
      notifyListeners();
      return false;
    }

    isPublishing = true;
    error = null;
    notifyListeners();

    try {
      await _service.publish(
        Announcement(
          title: t,
          message: m,
          type: type,
          createdBy: createdBy,
          authorName: authorName,
        ),
      );
      return true;
    } catch (e) {
      error = 'No se pudo publicar el anuncio: $e';
      return false;
    } finally {
      isPublishing = false;
      notifyListeners();
    }
  }

  Future<void> deactivate(String id) => _service.deactivate(id);
}
