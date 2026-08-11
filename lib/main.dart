import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'firebase_options.dart';

/// 백그라운드/종료 상태에서 도착한 FCM 메시지 핸들러.
///
/// 알림 표시는 시스템(안드로이드/iOS)이 담당하므로 별도 처리는 없다. 등록해 두면
/// 데이터 메시지 수신 경로가 일관되고, 미등록 시 뜨는 경고도 사라진다.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  runApp(const ProviderScope(child: FutsalConnectApp()));
}
