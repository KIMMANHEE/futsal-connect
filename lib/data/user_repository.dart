import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';

/// Firestore 인스턴스.
final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

/// 사용자 프로필(`users/{uid}`) 저장/조회 리포지토리.
final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(ref.watch(firestoreProvider));
});

class UserRepository {
  UserRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  /// 프로필 생성/갱신. 기존 값과 병합(merge)한다.
  Future<void> saveProfile(UserProfile profile) {
    return _users.doc(profile.uid).set(profile.toMap(), SetOptions(merge: true));
  }

  /// 특정 사용자의 프로필을 실시간 구독한다. 문서가 없으면 null.
  Stream<UserProfile?> watchProfile(String uid) {
    return _users.doc(uid).snapshots().map((doc) {
      final data = doc.data();
      if (data == null) return null;
      return UserProfile.fromMap(uid, data);
    });
  }

  /// 프로필 사진 URL만 갱신한다(다른 필드는 건드리지 않음).
  Future<void> updatePhotoUrl(String uid, String url) {
    return _users.doc(uid).set({'photoUrl': url}, SetOptions(merge: true));
  }

  /// 회원 탈퇴 시 사용자 문서(users/{uid})를 삭제한다.
  ///
  /// 계정 삭제(Auth) 전에, 인증된 상태에서 호출해야 한다(보안 규칙상 본인만 삭제
  /// 가능). 동호회 멤버십·메시지 등 부수 데이터의 정리는 서버(Cloud Functions)에서
  /// 별도로 처리할 수 있다.
  Future<void> deleteUserData(String uid) {
    return _users.doc(uid).delete();
  }

  /// FCM 토큰을 사용자 문서에 추가한다(여러 기기 지원, 중복은 무시).
  Future<void> addFcmToken(String uid, String token) {
    return _users.doc(uid).set(
      {
        'fcmTokens': FieldValue.arrayUnion([token]),
      },
      SetOptions(merge: true),
    );
  }

  /// FCM 토큰 제거(로그아웃 시).
  Future<void> removeFcmToken(String uid, String token) {
    return _users.doc(uid).set(
      {
        'fcmTokens': FieldValue.arrayRemove([token]),
      },
      SetOptions(merge: true),
    );
  }

  /// 여러 uid의 프로필을 한 번에 조회한다(문서 id whereIn, 30개씩 분할).
  /// 프로필 문서가 없는 uid는 결과에서 제외된다.
  Future<List<UserProfile>> getProfiles(List<String> uids) async {
    if (uids.isEmpty) return const [];
    final result = <UserProfile>[];
    for (var i = 0; i < uids.length; i += 30) {
      final chunk = uids.sublist(i, math.min(i + 30, uids.length));
      final snap =
          await _users.where(FieldPath.documentId, whereIn: chunk).get();
      result.addAll(
          snap.docs.map((d) => UserProfile.fromMap(d.id, d.data())));
    }
    return result;
  }
}
