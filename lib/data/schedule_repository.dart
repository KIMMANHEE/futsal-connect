import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/match_schedule.dart';
import 'user_repository.dart' show firestoreProvider;

final scheduleRepositoryProvider = Provider<ScheduleRepository>((ref) {
  return ScheduleRepository(ref.watch(firestoreProvider));
});

class ScheduleRepository {
  ScheduleRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String clubId) =>
      _db.collection('clubs').doc(clubId).collection('schedules');

  Future<void> create({
    required String clubId,
    required String title,
    required DateTime dateTime,
    required String place,
    required String memo,
    required String createdBy,
    required String createdByName,
  }) {
    return _col(clubId).add({
      'title': title.trim(),
      'dateTime': Timestamp.fromDate(dateTime),
      'place': place.trim(),
      'memo': memo.trim(),
      'createdBy': createdBy,
      'createdByName': createdByName,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 경기 일시 오름차순(가까운 경기부터) 실시간 스트림.
  Stream<List<MatchSchedule>> watch(String clubId) {
    return _col(clubId)
        .orderBy('dateTime')
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => MatchSchedule.fromDoc(clubId, d.id, d.data()))
            .toList());
  }

  Future<void> delete({required String clubId, required String id}) {
    return _col(clubId).doc(id).delete();
  }
}
