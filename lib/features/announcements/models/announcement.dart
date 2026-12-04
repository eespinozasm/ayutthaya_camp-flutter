import 'package:cloud_firestore/cloud_firestore.dart';

/// Tipos válidos: 'general' (📢), 'suspension' (🚫), 'producto' (🛍️)
class Announcement {
  final String? id;
  final String title;
  final String message;
  final String type;
  final bool active;
  final DateTime? createdAt;
  final String createdBy;
  final String authorName;

  const Announcement({
    this.id,
    required this.title,
    required this.message,
    this.type = 'general',
    this.active = true,
    this.createdAt,
    required this.createdBy,
    required this.authorName,
  });

  Map<String, dynamic> toMap() => {
        'title': title,
        'message': message,
        'type': type,
        'active': active,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': createdBy,
        'authorName': authorName,
      };

  factory Announcement.fromMap(String id, Map<String, dynamic> map) {
    return Announcement(
      id: id,
      title: map['title'] ?? '',
      message: map['message'] ?? '',
      type: map['type'] ?? 'general',
      active: map['active'] ?? true,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      createdBy: map['createdBy'] ?? '',
      authorName: map['authorName'] ?? '',
    );
  }
}
