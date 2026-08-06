import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `clubs/{clubId}/messages/{msgId}` 문서에 대응하는 채팅 메시지.
class ClubMessage {
  const ClubMessage({
    required this.id,
    required this.senderUid,
    required this.senderName,
    required this.text,
    this.createdAt,
  });

  final String id;
  final String senderUid;
  final String senderName;
  final String text;
  final DateTime? createdAt;

  /// 이름 앞 2글자(아바타용).
  String get initials => senderName.isEmpty
      ? '?'
      : (senderName.length >= 2 ? senderName.substring(0, 2) : senderName);

  /// "HH:mm" 형식의 시각(없으면 빈 문자열).
  String get timeLabel {
    final t = createdAt;
    if (t == null) return '';
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }

  factory ClubMessage.fromDoc(String id, Map<String, dynamic> map) {
    return ClubMessage(
      id: id,
      senderUid: (map['senderUid'] as String?) ?? '',
      senderName: (map['senderName'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
