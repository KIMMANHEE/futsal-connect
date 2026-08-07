import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/user_repository.dart';

/// FCM 초기화: 알림 권한을 요청하고, 현재 사용자 문서에 토큰을 저장한다.
///
/// 로그인 직후 호출한다. 토큰 갱신(onTokenRefresh)도 구독해 최신 상태를 유지한다.
/// 알림 표시는 앱이 백그라운드/종료 상태일 때 시스템이 자동 처리한다(알림 메시지).
class FcmService {
  FcmService(this._ref);

  final Ref _ref;
  bool _refreshBound = false;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  Future<void> syncForUser(String uid) async {
    try {
      await _messaging.requestPermission();
      final token = await _messaging.getToken();
      if (token != null) {
        await _ref.read(userRepositoryProvider).addFcmToken(uid, token);
      }
      if (!_refreshBound) {
        _refreshBound = true;
        _messaging.onTokenRefresh.listen((t) {
          _ref.read(userRepositoryProvider).addFcmToken(uid, t);
        });
      }
    } catch (e) {
      // 권한 거부/미지원 등은 조용히 무시(앱 동작에는 영향 없음).
      debugPrint('FCM sync 실패: $e');
    }
  }
}

final fcmServiceProvider = Provider<FcmService>((ref) => FcmService(ref));
