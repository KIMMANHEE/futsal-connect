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

  /// 부적절한 메시지를 신고한다. 최상위 `reports` 컬렉션에 접수되어 운영자가
  /// 검토·조치한다(24시간 내). Apple 심사 지침 1.2(사용자 생성 콘텐츠)의
  /// "불쾌한 콘텐츠 신고" 요건을 충족한다.
  Future<void> reportMessage({
    required String clubId,
    required ClubMessage message,
    required String reporterUid,
  }) {
    return _db.collection('reports').add({
      'type': 'chat_message',
      'clubId': clubId,
      'messageId': message.id,
      'reportedUid': message.senderUid,
      'reportedName': message.senderName,
      'text': message.text,
      'reporterUid': reporterUid,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
