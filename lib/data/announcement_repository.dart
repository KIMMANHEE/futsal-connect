import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/announcement.dart';
import 'user_repository.dart' show firestoreProvider;

final announcementRepositoryProvider =
    Provider<AnnouncementRepository>((ref) {
  return AnnouncementRepository(ref.watch(firestoreProvider));
});

class AnnouncementRepository {
  AnnouncementRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String clubId) =>
      _db.collection('clubs').doc(clubId).collection('announcements');

  Future<void> create({
    required String clubId,
    required String title,
    required String body,
    required String createdBy,
    required String createdByName,
  }) {
    return _col(clubId).add({
      'title': title.trim(),
      'body': body.trim(),
      'createdBy': createdBy,
      'createdByName': createdByName,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<Announcement>> watch(String clubId) {
    return _col(clubId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Announcement.fromDoc(clubId, d.id, d.data()))
            .toList());
  }

  Future<void> delete({required String clubId, required String id}) {
    return _col(clubId).doc(id).delete();
  }
}
