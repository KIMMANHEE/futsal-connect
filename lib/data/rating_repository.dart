import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'user_repository.dart' show firestoreProvider;

final ratingRepositoryProvider = Provider<RatingRepository>((ref) {
  return RatingRepository(ref.watch(firestoreProvider));
});

/// 회원 상호 등급 평가(`clubs/{clubId}/ratings/{raterUid}`) 리포지토리.
///
/// 각 평가자 문서에 `scores: {targetUid: level(1~11)}` 맵을 저장한다.
/// 일반 등급(평균)은 모든 평가자 문서를 모아 target별 평균으로 계산한다.
class RatingRepository {
  RatingRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String clubId) =>
      _db.collection('clubs').doc(clubId).collection('ratings');

  static Map<String, int> _parseScores(Map<String, dynamic>? data) {
    final raw = (data?['scores'] as Map?) ?? const {};
    final out = <String, int>{};
    raw.forEach((k, v) {
      if (k is String && v is num) out[k] = v.toInt();
    });
    return out;
  }

  /// 내가 매긴 점수(targetUid -> level). 문서가 없으면 빈 맵.
  Stream<Map<String, int>> watchMine(String clubId, String raterUid) {
    return _col(clubId)
        .doc(raterUid)
        .snapshots()
        .map((d) => _parseScores(d.data()));
  }

  /// 특정 대상에 대한 내 점수만 설정/변경한다.
  Future<void> setScore(
      String clubId, String raterUid, String targetUid, int level) {
    return _col(clubId).doc(raterUid).set(
      {
        'scores': {targetUid: level},
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// 동호회 전체 평가 문서의 scores 맵 목록(평균 계산용).
  Stream<List<Map<String, int>>> watchAll(String clubId) {
    return _col(clubId).snapshots().map(
        (snap) => snap.docs.map((d) => _parseScores(d.data())).toList());
  }
}
