import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `clubs/{clubId}/settlements/{id}` 문서에 대응하는 정산 모델.
class Settlement {
  const Settlement({
    required this.id,
    required this.clubId,
    required this.title,
    required this.perPerson,
    required this.paidUids,
    required this.createdBy,
    this.createdAt,
  });

  final String id;
  final String clubId;
  final String title;

  /// 1인당 참여비(원).
  final int perPerson;

  /// 납부 완료한 멤버 uid 목록.
  final List<String> paidUids;
  final String createdBy;
  final DateTime? createdAt;

  int get paidCount => paidUids.length;

  /// 지금까지 걷힌 금액.
  int get collected => paidCount * perPerson;

  bool isPaid(String uid) => paidUids.contains(uid);

  Map<String, dynamic> toMap() => {
        'title': title,
        'perPerson': perPerson,
        'paidUids': paidUids,
        'createdBy': createdBy,
        'createdAt': FieldValue.serverTimestamp(),
      };

  factory Settlement.fromDoc(
      String clubId, String id, Map<String, dynamic> map) {
    return Settlement(
      id: id,
      clubId: clubId,
      title: (map['title'] as String?) ?? '',
      perPerson: (map['perPerson'] as num?)?.toInt() ?? 0,
      paidUids:
          (map['paidUids'] as List?)?.whereType<String>().toList() ?? const [],
      createdBy: (map['createdBy'] as String?) ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
