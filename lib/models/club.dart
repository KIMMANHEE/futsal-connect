import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `clubs/{clubId}` 문서에 대응하는 동호회 모델.
class Club {
  const Club({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.inviteCode,
    required this.memberUids,
    this.createdAt,
  });

  final String id;
  final String name;
  final String ownerUid;
  final String inviteCode;
  final List<String> memberUids;
  final DateTime? createdAt;

  int get memberCount => memberUids.length;

  /// Firestore 문서(id + data)에서 복원.
  factory Club.fromDoc(String id, Map<String, dynamic> map) {
    return Club(
      id: id,
      name: (map['name'] as String?) ?? '',
      ownerUid: (map['ownerUid'] as String?) ?? '',
      inviteCode: (map['inviteCode'] as String?) ?? '',
      memberUids:
          (map['memberUids'] as List?)?.whereType<String>().toList() ?? const [],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
