import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `clubs/{clubId}/announcements/{id}` 문서에 대응하는 공지.
class Announcement {
  const Announcement({
    required this.id,
    required this.clubId,
    required this.title,
    required this.body,
    required this.createdBy,
    required this.createdByName,
    this.createdAt,
  });

  final String id;
  final String clubId;
  final String title;
  final String body;
  final String createdBy;
  final String createdByName;
  final DateTime? createdAt;

  /// "2026.08.07" 형식의 날짜(없으면 빈 문자열).
  String get dateLabel {
    final t = createdAt;
    if (t == null) return '';
    return '${t.year}.${t.month.toString().padLeft(2, '0')}.'
        '${t.day.toString().padLeft(2, '0')}';
  }

  factory Announcement.fromDoc(
      String clubId, String id, Map<String, dynamic> map) {
    return Announcement(
      id: id,
      clubId: clubId,
      title: (map['title'] as String?) ?? '',
      body: (map['body'] as String?) ?? '',
      createdBy: (map['createdBy'] as String?) ?? '',
      createdByName: (map['createdByName'] as String?) ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
