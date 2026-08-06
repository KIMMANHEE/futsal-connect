import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/match_vote.dart';
import 'user_repository.dart' show firestoreProvider;

final voteRepositoryProvider = Provider<VoteRepository>((ref) {
  return VoteRepository(ref.watch(firestoreProvider));
});

class VoteRepository {
  VoteRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _votes(String clubId) =>
      _db.collection('clubs').doc(clubId).collection('votes');

  /// 경기 투표 생성.
  Future<void> createVote({
    required String clubId,
    required String title,
    required String matchInfo,
    required String place,
    required String createdBy,
  }) {
    return _votes(clubId).add({
      'title': title.trim(),
      'matchInfo': matchInfo.trim(),
      'place': place.trim(),
      'createdBy': createdBy,
      'responses': <String, String>{},
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 동호회의 투표 목록(최신순) 실시간 구독.
  Stream<List<MatchVote>> watchVotes(String clubId) {
    return _votes(clubId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => MatchVote.fromDoc(clubId, d.id, d.data()))
            .toList());
  }

  /// 내 응답 저장/변경. responses 맵에서 내 uid 키만 갱신한다.
  Future<void> respond({
    required String clubId,
    required String voteId,
    required String uid,
    required VoteChoice choice,
  }) {
    return _votes(clubId).doc(voteId).set(
      {
        'responses': {uid: choice.name},
      },
      SetOptions(merge: true),
    );
  }
}
