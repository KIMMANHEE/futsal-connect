import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/dues.dart';
import '../models/fee.dart';
import 'user_repository.dart' show firestoreProvider;

final duesRepositoryProvider = Provider<DuesRepository>((ref) {
  return DuesRepository(ref.watch(firestoreProvider));
});

/// 월 회비(`clubs/{clubId}/dues/{yyyy-MM}`) 리포지토리.
class DuesRepository {
  DuesRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String clubId, String month) =>
      _db.collection('clubs').doc(clubId).collection('dues').doc(month);

  Stream<MonthlyDues> watch(String clubId, String month) {
    return _doc(clubId, month).snapshots().map((d) {
      final data = d.data();
      return data == null
          ? MonthlyDues.empty(month)
          : MonthlyDues.fromDoc(month, data);
    });
  }

  Future<void> setDues(
      String clubId, String month, int amount, Account account) {
    return _doc(clubId, month).set(
      {'amount': amount, 'account': account.toMap()},
      SetOptions(merge: true),
    );
  }

  Future<void> setPayment(String clubId, String month, String uid,
      {required bool paid, String? paidByUid}) {
    return _doc(clubId, month).set(
      {
        'payments': {
          uid: {'paid': paid, if (paidByUid != null) 'paidByUid': paidByUid}
        }
      },
      SetOptions(merge: true),
    );
  }
}
