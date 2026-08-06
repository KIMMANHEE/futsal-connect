import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// 스플래시 화면 (브랜딩).
///
/// 로그인 상태 확인이 끝나면 라우터 리다이렉트가 자동으로 로그인 또는 메인
/// 화면으로 이동시킨다. (별도 타이머 불필요)
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('⚽', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 16),
            Text(
              'Futsal Connect',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text('풋살 동호회 관리',
                style: TextStyle(fontSize: 14, color: palette.textSecondary)),
            const SizedBox(height: 24),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
