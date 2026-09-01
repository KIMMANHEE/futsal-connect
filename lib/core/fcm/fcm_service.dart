import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/user_repository.dart';
import '../../features/club/club_providers.dart';
import '../router/app_router.dart';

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
  bool _tapBound = false;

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

      // iOS는 FCM 토큰이 APNs 토큰 발급 후에야 나온다. 앱 최초 실행 시
      // APNs 등록이 끝나기 전에 getToken()을 부르면 null이 나와 토큰이
      // 저장되지 않는다. APNs 토큰을 잠깐(최대 ~5초) 기다렸다가 요청한다.
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        for (var i = 0; i < 10; i++) {
          final apns = await _messaging.getAPNSToken();
          if (apns != null) break;
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }

      var token = await _messaging.getToken();
      // 첫 시도가 null이면(아직 준비 중) 짧게 대기 후 한 번 더 시도.
      if (token == null) {
        await Future.delayed(const Duration(seconds: 2));
        token = await _messaging.getToken();
      }
      if (token != null) {
        await _ref.read(userRepositoryProvider).addFcmToken(uid, token);
      }
      if (!_refreshBound) {
        _refreshBound = true;
        _messaging.onTokenRefresh.listen((t) {
          _ref.read(userRepositoryProvider).addFcmToken(uid, t);
        });
      }
      await _bindTapHandlers();
    } catch (e) {
      // 권한 거부/미지원 등은 조용히 무시(앱 동작에는 영향 없음).
      debugPrint('FCM sync 실패: $e');
    }
  }

  /// 알림 진단: 권한/APNs 토큰/FCM 토큰 상태를 수집한다(문제 파악용).
  /// FCM 토큰을 얻으면 현재 사용자 문서에 저장도 시도한다.
  Future<Map<String, String>> diagnostics({String? uid}) async {
    final out = <String, String>{};
    try {
      await _messaging.requestPermission();
      final settings = await _messaging.getNotificationSettings();
      out['알림 권한'] = settings.authorizationStatus.name;
    } catch (e) {
      out['알림 권한'] = '오류: $e';
    }
    // iOS: APNs 토큰 (없으면 애플 푸시 등록 실패)
    try {
      String? apns;
      for (var i = 0; i < 6; i++) {
        apns = await _messaging.getAPNSToken();
        if (apns != null) break;
        await Future.delayed(const Duration(milliseconds: 500));
      }
      out['APNs 토큰'] = apns == null ? '없음(null) ❌' : '있음 ✅';
    } catch (e) {
      out['APNs 토큰'] = '오류: $e';
    }
    // FCM 토큰
    try {
      final token = await _messaging.getToken();
      if (token == null) {
        out['FCM 토큰'] = '없음(null) ❌';
      } else {
        final head = token.length >= 12 ? token.substring(0, 12) : token;
        out['FCM 토큰'] = '있음 ✅ ($head…)';
        if (uid != null) {
          await _ref.read(userRepositoryProvider).addFcmToken(uid, token);
          out['저장'] = '이 기기 토큰 등록 완료';
        }
      }
    } catch (e) {
      out['FCM 토큰'] = '오류: $e';
    }
    return out;
  }

  /// 로그아웃 시 이 기기의 FCM 토큰을 사용자 문서에서 제거한다.
  /// (다른 계정 로그인 후 옛 토큰으로 알림이 잘못 가는 것을 방지)
  Future<void> clearForUser(String uid) async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await _ref.read(userRepositoryProvider).removeFcmToken(uid, token);
      }
    } catch (_) {}
  }

  /// 알림 탭 → 해당 화면으로 이동하도록 핸들러를 바인딩한다(한 번만).
  Future<void> _bindTapHandlers() async {
    if (_tapBound) return;
    _tapBound = true;
    // 백그라운드에서 알림 탭으로 앱을 연 경우.
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _handleTap(m.data));
    // 종료 상태에서 알림 탭으로 앱을 처음 연 경우(라우터가 준비된 뒤 이동).
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      Future.delayed(
          const Duration(milliseconds: 600), () => _handleTap(initial.data));
    }
  }

  /// 알림 data 페이로드를 보고 대상 화면으로 이동한다.
  void _handleTap(Map<String, dynamic> data) {
    final type = data['type'];
    if (type != 'settlement_request' && type != 'settlement_due') return;
    final clubId = data['clubId'] as String?;
    final gameDayId = data['gameDayId'] as String?;
    if (gameDayId == null) return;
    try {
      if (clubId != null) {
        _ref.read(selectedClubIdProvider.notifier).state = clubId;
      }
      _ref.read(routerProvider).push('/gameday/$gameDayId/settle');
    } catch (e) {
      debugPrint('알림 이동 실패: $e');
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
    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (resp) {
        final payload = resp.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final data = (jsonDecode(payload) as Map).cast<String, dynamic>();
          _handleTap(data);
        } catch (_) {
          // 페이로드 파싱 실패는 무시.
        }
      },
    );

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
    // 탭 시 이동을 위해 data 페이로드를 함께 싣는다.
    final payload = message.data.isEmpty ? null : jsonEncode(message.data);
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
      payload: payload,
    );
  }
}

final fcmServiceProvider = Provider<FcmService>((ref) => FcmService(ref));
