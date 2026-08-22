import 'dart:async';

import 'package:flutter/foundation.dart';

/// go_router의 `refreshListenable`에 스트림을 연결하기 위한 어댑터.
///
/// 스트림(예: 로그인 상태 변화)이 이벤트를 방출할 때마다 라우터가 redirect를
/// 다시 평가하도록 [notifyListeners]를 호출한다.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  /// 스트림 외의 소스(예: 프로필 문서 상태·인증 컨트롤러 로딩) 변화에도
  /// 라우터가 redirect를 다시 평가하도록 외부에서 호출한다.
  void poke() => notifyListeners();

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
