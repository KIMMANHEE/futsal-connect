import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/rps_result.dart';
import 'user_repository.dart' show firestoreProvider;

final rpsRepositoryProvider = Provider<RpsRepository>((ref) {
  return RpsRepository(ref.watch(firestoreProvider));
});

/// 동호회별 실시간 가위바위보 결과(`clubs/{clubId}/rps/current`) 리포지토리.
class RpsRepository {
  RpsRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String clubId) =>
      _db.collection('clubs').doc(clubId).collection('rps').doc('current');

  Stream<RpsResult?> watch(String clubId) {
    return _doc(clubId).snapshots().map((d) {
      final data = d.data();
      return data == null ? null : RpsResult.fromMap(data);
    });
  }

  Future<void> draw(String clubId, RpsResult result) {
    return _doc(clubId).set(result.toMap());
  }
}
