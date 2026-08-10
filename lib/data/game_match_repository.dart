import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/game_match.dart';
import 'user_repository.dart' show firestoreProvider;

final gameMatchRepositoryProvider = Provider<GameMatchRepository>((ref) {
  return GameMatchRepository(ref.watch(firestoreProvider));
});

/// 세션 내 경기(`clubs/{clubId}/gamedays/{gdId}/matches`) 리포지토리.
class GameMatchRepository {
  GameMatchRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String clubId, String gdId) =>
      _db
          .collection('clubs')
          .doc(clubId)
          .collection('gamedays')
          .doc(gdId)
          .collection('matches');

  /// 새 경기를 시작한다(진행 중 상태로 생성).
  Future<String> start({
    required String clubId,
    required String gdId,
    required String teamA,
    required String teamB,
    required int durationMin,
  }) async {
    final doc = await _col(clubId, gdId).add({
      'teamA': teamA,
      'teamB': teamB,
      'durationMin': durationMin,
      'scoreA': 0,
      'scoreB': 0,
      'playing': true,
      'startedAtMs': DateTime.now().millisecondsSinceEpoch,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  /// 시작 순서(오래된 것부터) 실시간 스트림.
  Stream<List<GameMatch>> watch(String clubId, String gdId) {
    return _col(clubId, gdId).orderBy('startedAtMs').snapshots().map(
        (snap) =>
            snap.docs.map((d) => GameMatch.fromDoc(d.id, d.data())).toList());
  }

  Future<void> setScore(String clubId, String gdId, String id,
      {required int scoreA, required int scoreB}) {
    return _col(clubId, gdId).doc(id).set(
      {'scoreA': scoreA < 0 ? 0 : scoreA, 'scoreB': scoreB < 0 ? 0 : scoreB},
      SetOptions(merge: true),
    );
  }

  Future<void> end(String clubId, String gdId, String id) {
    return _col(clubId, gdId).doc(id).set(
      {'playing': false, 'endedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
  }

  Future<void> delete(String clubId, String gdId, String id) {
    return _col(clubId, gdId).doc(id).delete();
  }
}
