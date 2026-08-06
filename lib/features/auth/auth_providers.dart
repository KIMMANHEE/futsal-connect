import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 인증 관련 Riverpod provider 및 컨트롤러.
///
/// 2단계: 이메일/비밀번호 로그인·회원가입·로그아웃을 Firebase Auth로 처리한다.
/// (Google/Apple/카카오는 다음 단계에서 추가)

/// FirebaseAuth 인스턴스.
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

/// 로그인 상태 스트림. 로그인 시 [User], 로그아웃 시 null을 방출한다.
/// 라우터 리다이렉트와 화면 표시에 사용한다.
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(firebaseAuthProvider).authStateChanges();
});

/// 로그인/회원가입/로그아웃 동작을 담당하는 컨트롤러.
///
/// 화면은 이 컨트롤러의 메서드를 호출하고, 결과 화면 전환은 라우터 리다이렉트가
/// [authStateProvider]를 구독해 자동 처리한다. UI 로딩 표시는 이 AsyncNotifier의
/// 상태(isLoading)로 관리한다.
class AuthController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  FirebaseAuth get _auth => ref.read(firebaseAuthProvider);

  /// 이메일/비밀번호 로그인.
  Future<void> signIn({required String email, required String password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    });
  }

  /// 이메일/비밀번호 회원가입. 선택적으로 표시 이름을 설정한다.
  Future<void> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final name = displayName?.trim();
      if (name != null && name.isNotEmpty) {
        await cred.user?.updateDisplayName(name);
      }
    });
  }

  /// 로그아웃.
  Future<void> signOut() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _auth.signOut());
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, void>(AuthController.new);

/// FirebaseAuthException 코드를 한국어 메시지로 변환한다.
String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return '이메일 형식이 올바르지 않습니다.';
      case 'user-disabled':
        return '비활성화된 계정입니다.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return '이메일 또는 비밀번호가 올바르지 않습니다.';
      case 'email-already-in-use':
        return '이미 가입된 이메일입니다.';
      case 'weak-password':
        return '비밀번호는 6자 이상이어야 합니다.';
      case 'network-request-failed':
        return '네트워크 연결을 확인해주세요.';
      case 'too-many-requests':
        return '잠시 후 다시 시도해주세요.';
      default:
        return error.message ?? '인증 중 오류가 발생했습니다.';
    }
  }
  return '오류가 발생했습니다. 다시 시도해주세요.';
}
