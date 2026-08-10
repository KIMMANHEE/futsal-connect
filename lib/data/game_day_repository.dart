import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    required String createdBy,
    required String createdByName,
  }) async {
    final doc = await _col(clubId).add({
      'title': title.trim(),
      'dateTime': Timestamp.fromDate(dateTime),
      'place': place.trim(),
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

  Future<void> delete(String clubId, String id) {
    return _col(clubId).doc(id).delete();
  }
}
