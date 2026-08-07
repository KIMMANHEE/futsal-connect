import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/fcm/fcm_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/auth_providers.dart';

/// 앱 루트 위젯. 라우터 + 라이트/다크 테마 연결.
class FutsalConnectApp extends ConsumerWidget {
  const FutsalConnectApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    // 로그인하면 FCM 토큰을 저장한다.
    ref.listen(authStateProvider, (prev, next) {
      final user = next.valueOrNull;
      if (user != null) {
        ref.read(fcmServiceProvider).syncForUser(user.uid);
      }
    });
    return MaterialApp.router(
      title: 'Futsal Connect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
