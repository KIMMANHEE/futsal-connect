import 'package:cloud_firestore/cloud_firestore.dart';

import 'fee.dart';

/// Firestore `clubs/{clubId}` 문서에 대응하는 동호회 모델.
class Club {
  const Club({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.inviteCode,
    required this.memberUids,
    this.settlementManagerUid,
    this.sessionManagerUids = const [],
    this.lastSettlementAccount,
    this.createdAt,
  });

  final String id;
  final String name;
  final String ownerUid;
  final String inviteCode;
  final List<String> memberUids;

  /// 회장이 지정한 정산 담당자(없으면 null). 회장과 함께 종료 알림을 받고
  /// 구장비 금액·계좌를 설정할 수 있다.
  final String? settlementManagerUid;

  /// 회장이 세션 생성 권한을 부여한 멤버 uid 목록(회장은 항상 가능).
  final List<String> sessionManagerUids;

  /// 가장 최근 정산에 사용한 받는 계좌(다음 정산 계좌 입력의 기본값으로 재사용).
  /// 금액은 저장하지 않는다.
  final Account? lastSettlementAccount;

  final DateTime? createdAt;

  int get memberCount => memberUids.length;

  /// 정산(금액·계좌 설정) 권한이 있는 사람인지: 회장 또는 지정 담당자.
  bool canSettle(String? uid) =>
      uid != null && (uid == ownerUid || uid == settlementManagerUid);

  /// 경기 세션 생성 권한이 있는 사람인지: 회장 또는 권한을 부여받은 멤버.
  bool canManageSessions(String? uid) =>
      uid != null && (uid == ownerUid || sessionManagerUids.contains(uid));

  /// Firestore 문서(id + data)에서 복원.
  factory Club.fromDoc(String id, Map<String, dynamic> map) {
    return Club(
      id: id,
      name: (map['name'] as String?) ?? '',
      ownerUid: (map['ownerUid'] as String?) ?? '',
      inviteCode: (map['inviteCode'] as String?) ?? '',
      memberUids:
          (map['memberUids'] as List?)?.whereType<String>().toList() ?? const [],
      settlementManagerUid: (map['settlementManagerUid'] as String?),
      sessionManagerUids:
          (map['sessionManagerUids'] as List?)?.whereType<String>().toList() ??
              const [],
      lastSettlementAccount: map['lastSettlementAccount'] == null
          ? null
          : Account.fromMap(
              (map['lastSettlementAccount'] as Map).cast<String, dynamic>()),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
