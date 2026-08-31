import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/club.dart';
import '../models/fee.dart';
import 'user_repository.dart' show firestoreProvider;

/// 동호회 관련 오류(사용자에게 보여줄 메시지 포함).
class ClubException implements Exception {
  ClubException(this.message);
  final String message;
  @override
  String toString() => message;
}

final clubRepositoryProvider = Provider<ClubRepository>((ref) {
  return ClubRepository(ref.watch(firestoreProvider));
});

class ClubRepository {
  ClubRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _clubs =>
      _db.collection('clubs');

  static const _codeChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  String _generateInviteCode([int length = 6]) {
    final rand = Random.secure();
    return List.generate(
      length,
      (_) => _codeChars[rand.nextInt(_codeChars.length)],
    ).join();
  }

  /// 동호회 생성. 생성자를 owner이자 첫 멤버로 등록하고 초대 코드를 만든다.
  /// 생성된 [Club]의 문서 id와 초대 코드를 담아 반환한다.
  Future<Club> createClub({required String name, required String ownerUid}) async {
    final code = _generateInviteCode();
    final doc = _clubs.doc();
    await doc.set({
      'name': name.trim(),
      'ownerUid': ownerUid,
      'inviteCode': code,
      'memberUids': [ownerUid],
      'createdAt': FieldValue.serverTimestamp(),
    });
    return Club(
      id: doc.id,
      name: name.trim(),
      ownerUid: ownerUid,
      inviteCode: code,
      memberUids: [ownerUid],
    );
  }

  /// 초대 코드로 동호회 가입. 코드가 없으면 [ClubException].
  Future<Club> joinByInviteCode({
    required String code,
    required String uid,
  }) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) {
      throw ClubException('초대 코드를 입력해주세요.');
    }
    final query = await _clubs
        .where('inviteCode', isEqualTo: normalized)
        .limit(1)
        .get();
    if (query.docs.isEmpty) {
      throw ClubException('해당 초대 코드의 동호회를 찾을 수 없습니다.');
    }
    final doc = query.docs.first;
    final club = Club.fromDoc(doc.id, doc.data());
    if (!club.memberUids.contains(uid)) {
      await doc.reference.update({
        'memberUids': FieldValue.arrayUnion([uid]),
      });
    }
    return club;
  }

  /// 내가 속한 동호회 목록을 실시간 구독한다.
  Stream<List<Club>> watchMyClubs(String uid) {
    return _clubs
        .where('memberUids', arrayContains: uid)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => Club.fromDoc(d.id, d.data())).toList());
  }

  /// 특정 동호회 실시간 구독.
  Stream<Club?> watchClub(String clubId) {
    return _clubs.doc(clubId).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : Club.fromDoc(doc.id, data);
    });
  }

  /// 동호회 나가기(멤버 목록에서 자신 제거).
  Future<void> leaveClub({required String clubId, required String uid}) {
    return _clubs.doc(clubId).update({
      'memberUids': FieldValue.arrayRemove([uid]),
    });
  }

  /// 마지막 정산에 쓴 받는 계좌를 저장한다(다음 정산 계좌 입력 기본값 재사용).
  Future<void> setLastSettlementAccount(String clubId, Account account) {
    return _clubs.doc(clubId).set(
      {'lastSettlementAccount': account.toMap()},
      SetOptions(merge: true),
    );
  }

  /// 정산 담당자 지정(해제하려면 [uid]에 null 전달).
  Future<void> setSettlementManager({
    required String clubId,
    required String? uid,
  }) {
    return _clubs.doc(clubId).set(
      {'settlementManagerUid': uid},
      SetOptions(merge: true),
    );
  }

  /// 세션 생성 권한 부여/해제([grant]가 true면 추가, false면 제거).
  Future<void> setSessionManager({
    required String clubId,
    required String uid,
    required bool grant,
  }) {
    return _clubs.doc(clubId).update({
      'sessionManagerUids':
          grant ? FieldValue.arrayUnion([uid]) : FieldValue.arrayRemove([uid]),
    });
  }
}
