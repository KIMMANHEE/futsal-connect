import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../models/match_record.dart';
import 'user_repository.dart' show firestoreProvider;

final matchRepositoryProvider = Provider<MatchRepository>((ref) {
  return MatchRepository(ref.watch(firestoreProvider));
});

class MatchRepository {
  MatchRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _matches(String clubId) =>
      _db.collection('clubs').doc(clubId).collection('matches');

  /// 경기 결과 저장. [teams]가 있으면 팀별 참여 멤버(uid)도 함께 기록한다.
  Future<void> saveMatch({
    required String clubId,
    required int blue,
    required int yellow,
    required int red,
    required String createdBy,
    Map<TeamColorToken, List<String>>? teams,
  }) {
    return _matches(clubId).add({
      'blue': blue,
      'yellow': yellow,
      'red': red,
      'createdBy': createdBy,
      if (teams != null && teams.isNotEmpty)
        'teams': {for (final e in teams.entries) e.key.name: e.value},
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 경기 기록(최신순) 실시간 구독.
  Stream<List<MatchRecord>> watchMatches(String clubId) {
    return _matches(clubId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => MatchRecord.fromDoc(clubId, d.id, d.data()))
            .toList());
  }
}
