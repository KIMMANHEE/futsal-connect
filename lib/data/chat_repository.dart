import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/club_message.dart';
import 'user_repository.dart' show firestoreProvider;

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(firestoreProvider));
});

class ChatRepository {
  ChatRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _messages(String clubId) =>
      _db.collection('clubs').doc(clubId).collection('messages');

  /// 최근 메시지를 오래된→최신 순으로 실시간 구독한다(최근 100개).
  Stream<List<ClubMessage>> watchMessages(String clubId) {
    return _messages(clubId)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ClubMessage.fromDoc(d.id, d.data()))
            .toList()
            .reversed
            .toList());
  }

  /// 메시지 전송.
  Future<void> sendMessage({
    required String clubId,
    required String senderUid,
    required String senderName,
    required String text,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return Future.value();
    return _messages(clubId).add({
      'senderUid': senderUid,
      'senderName': senderName,
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
