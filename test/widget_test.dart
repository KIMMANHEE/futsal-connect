import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:futsal_connect/app.dart';

void main() {
  testWidgets('앱이 스플래시 화면으로 시작한다', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FutsalConnectApp()));
    await tester.pump();

    // 스플래시의 타이틀과 로고가 보인다.
    expect(find.text('Futsal Connect'), findsOneWidget);
    expect(find.text('풋살 동호회 관리'), findsOneWidget);
  });

  testWidgets('스플래시 2초 후 로그인 화면으로 전환된다', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FutsalConnectApp()));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // 로그인 화면의 요소가 보인다.
    expect(find.text('이메일'), findsOneWidget);
    expect(find.text('비밀번호'), findsOneWidget);
    expect(find.byType(TextFormField), findsWidgets);
  });
}
