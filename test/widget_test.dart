import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:futsal_connect/core/theme/app_theme.dart';
import 'package:futsal_connect/features/auth/splash_screen.dart';

// 참고: 전체 앱(FutsalConnectApp)은 Firebase 초기화가 필요해 위젯 테스트에서
// 직접 띄우지 않는다. 여기서는 Firebase에 의존하지 않는 순수 위젯을 검증한다.
void main() {
  testWidgets('스플래시 화면이 로고와 타이틀을 표시한다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const SplashScreen(),
      ),
    );

    expect(find.text('Futsal Connect'), findsOneWidget);
    expect(find.text('풋살 동호회 관리'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
