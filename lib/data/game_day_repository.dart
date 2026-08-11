import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/draft.dart';
import '../models/fee.dart';
import '../models/game_day.dart';
import '../models/match_vote.dart' show VoteChoice;
import 'user_repository.dart' show firestoreProvider;

final gameDayRepositoryProvider = Provider<GameDayRepository>((ref) {
  return GameDayRepository(ref.watch(firestoreProvider));
});

/// 경기 세션(`clubs/{clubId}/gamedays`) 리포지토리.
class GameDayRepository {
  GameDayRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String clubId) =>
      _db.collection('clubs').doc(clubId).collection('gamedays');

  Future<String> create({
    required String clubId,
    required String title,
    required DateTime dateTime,
    required String place,
    String memo = '',
    required String createdBy,
    required String createdByName,
  }) async {
    final doc = await _col(clubId).add({
      'title': title.trim(),
      'dateTime': Timestamp.fromDate(dateTime),
      'place': place.trim(),
      'memo': memo.trim(),
      'status': GameDayStatus.voting.name,
      'attendance': <String, String>{},
      'createdBy': createdBy,
      'createdByName': createdByName,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  /// 경기 일시 내림차순(최근 세션 먼저) 실시간 스트림.
  Stream<List<GameDay>> watch(String clubId) {
    return _col(clubId)
        .orderBy('dateTime', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => GameDay.fromDoc(clubId, d.id, d.data()))
            .toList());
  }

  Stream<GameDay?> watchOne(String clubId, String id) {
    return _col(clubId).doc(id).snapshots().map((d) {
      final data = d.data();
      return data == null ? null : GameDay.fromDoc(clubId, id, data);
    });
  }

  /// 내 출석 응답만 갱신한다.
  Future<void> setAttendance(
      String clubId, String id, String uid, VoteChoice choice) {
    return _col(clubId).doc(id).set(
      {
        'attendance': {uid: choice.name},
      },
      SetOptions(merge: true),
    );
  }

  Future<void> updateStatus(String clubId, String id, GameDayStatus status) {
    return _col(clubId).doc(id).set(
      {'status': status.name},
      SetOptions(merge: true),
    );
  }

  Future<void> setTeamCount(String clubId, String id, int teamCount) {
    return _col(clubId).doc(id).set(
      {'teamCount': teamCount},
      SetOptions(merge: true),
    );
  }

  /// 용병 목록을 통째로 저장한다.
  Future<void> setMercenaries(
      String clubId, String id, List<Mercenary> mercs) {
    return _col(clubId).doc(id).set(
      {'mercenaries': mercs.map((m) => m.toMap()).toList()},
      SetOptions(merge: true),
    );
  }

  /// 드래프트 상태를 저장한다(전체 갱신).
  Future<void> saveDraft(String clubId, String id, Draft draft) {
    return _col(clubId).doc(id).set(
      {'draft': draft.toMap(), 'status': GameDayStatus.drafting.name},
      SetOptions(merge: true),
    );
  }

  /// 드래프트를 초기화하고 투표 마감 상태로 되돌린다.
  Future<void> clearDraft(String clubId, String id) {
    return _col(clubId).doc(id).update({
      'draft': FieldValue.delete(),
      'status': GameDayStatus.locked.name,
    });
  }

  /// 순위별 구장비 + 계좌 설정.
  Future<void> setFee(String clubId, String id, FeeSettings fee) {
    return _col(clubId).doc(id).set(
      {'fee': fee.toMap()},
      SetOptions(merge: true),
    );
  }

  /// 구장비 정산 공지: 금액·계좌와 함께 참석자별 납부 금액([dues], uid→원)을
  /// 저장하고 공지 시각을 남긴다. Cloud Function이 이를 감지해 참석자에게
  /// 개인별 금액 푸시를 보낸다.
  Future<void> publishSettlement(
    String clubId,
    String id,
    FeeSettings fee,
    Map<String, int> dues,
  ) {
    return _col(clubId).doc(id).set(
      {
        'fee': fee.toMap(),
        'dues': dues,
        'settlementPublishedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// 한 사람의 납부 상태를 설정한다(대납이면 [paidByUid] 지정).
  Future<void> setPayment(String clubId, String id, String ref,
      {required bool paid, String? paidByUid}) {
    return _col(clubId).doc(id).set(
      {
        'payments': {
          ref: {'paid': paid, if (paidByUid != null) 'paidByUid': paidByUid}
        }
      },
      SetOptions(merge: true),
    );
  }

  Future<void> delete(String clubId, String id) {
    return _col(clubId).doc(id).delete();
  }
}
