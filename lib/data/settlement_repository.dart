import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/settlement.dart';
import 'user_repository.dart' show firestoreProvider;

final settlementRepositoryProvider = Provider<SettlementRepository>((ref) {
  return SettlementRepository(ref.watch(firestoreProvider));
});

class SettlementRepository {
  SettlementRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String clubId) =>
      _db.collection('clubs').doc(clubId).collection('settlements');

  Future<void> createSettlement({
    required String clubId,
    required String title,
    required int perPerson,
    required String createdBy,
  }) {
    return _col(clubId).add({
      'title': title.trim(),
      'perPerson': perPerson,
      'paidUids': <String>[],
      'createdBy': createdBy,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<Settlement>> watchSettlements(String clubId) {
    return _col(clubId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Settlement.fromDoc(clubId, d.id, d.data()))
            .toList());
  }

  /// 특정 멤버의 납부 상태를 설정한다.
  Future<void> setPaid({
    required String clubId,
    required String settlementId,
    required String uid,
    required bool paid,
  }) {
    return _col(clubId).doc(settlementId).update({
      'paidUids':
          paid ? FieldValue.arrayUnion([uid]) : FieldValue.arrayRemove([uid]),
    });
  }
}
