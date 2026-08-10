import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/user_repository.dart';

/// FCM 초기화: 알림 권한을 요청하고, 현재 사용자 문서에 토큰을 저장한다.
///
/// 로그인 직후 호출한다. 토큰 갱신(onTokenRefresh)도 구독해 최신 상태를 유지한다.
/// 앱이 백그라운드/종료 상태일 때의 알림은 시스템이 자동 표시하고,
/// 앱이 화면에 떠 있는(포그라운드) 동안에는 flutter_local_notifications로
/// 인앱 배너를 직접 띄운다.
class FcmService {
  FcmService(this._ref);

  final Ref _ref;
  bool _refreshBound = false;
  bool _foregroundBound = false;

  final _localNotifications = FlutterLocalNotificationsPlugin();

  /// 포그라운드 알림 표시에 사용할 Android 채널.
  static const _androidChannel = AndroidNotificationChannel(
    'futsal_connect_high',
    '풋살 커넥트 알림',
    description: '공지·투표 등 동호회 알림',
    importance: Importance.high,
  );

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  Future<void> syncForUser(String uid) async {
    try {
      await _messaging.requestPermission();
      await _initForegroundNotifications();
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

  /// 포그라운드에서 도착한 알림 메시지를 인앱 배너로 표시하도록 설정한다.
  /// (한 번만 초기화)
  Future<void> _initForegroundNotifications() async {
    if (_foregroundBound) return;
    _foregroundBound = true;

    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _localNotifications.initialize(initSettings);

    // Android 알림 채널 등록.
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_androidChannel);

    // 포그라운드 도착 메시지를 로컬 알림으로 다시 띄운다.
    FirebaseMessaging.onMessage.listen(_showLocalNotification);
  }

  void _showLocalNotification(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;
    _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.high,
          priority: Priority.high,
          // icon 미지정 시 initialize의 기본 아이콘(@mipmap/ic_launcher) 사용.
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }
}

final fcmServiceProvider = Provider<FcmService>((ref) => FcmService(ref));
