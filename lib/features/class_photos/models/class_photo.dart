import '../../schedules/models/schedule_override.dart';

/// Foto de una clase en una fecha (`class_photos/{scheduleId}_{YYYY-MM-DD}`).
/// La suben los admins y la ven ellos y quienes asistieron.
class ClassPhoto {
  final String id;
  final String url;
  final String uploadedByName;

  const ClassPhoto({
    required this.id,
    required this.url,
    this.uploadedByName = '',
  });

  static String idFor(String scheduleId, DateTime date) =>
      ScheduleOverride.docIdFor(scheduleId, date);

  /// Null si el documento aún no tiene la foto.
  static ClassPhoto? fromMap(String id, Map<String, dynamic>? data) {
    final url = data?['url'];
    if (url is! String || url.isEmpty) return null;
    return ClassPhoto(
      id: id,
      url: url,
      uploadedByName: data?['uploadedByName'] as String? ?? '',
    );
  }
}
