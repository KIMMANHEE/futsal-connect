import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/user_repository.dart';
import '../../models/models.dart';
import '../../models/user_profile.dart';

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

  /// 이메일/비밀번호 회원가입 + 프로필 저장.
  ///
  /// 계정 생성 → 표시 이름 설정 → Firestore `users/{uid}`에 프로필 저장까지
  /// 하나의 동작으로 처리한다. (화면 전환은 라우터 리다이렉트가 담당)
  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required Foot foot,
    required Position position,
    int? age,
    int? heightCm,
    int? weightKg,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user!;
      final trimmedName = name.trim();
      await user.updateDisplayName(trimmedName);
      await ref.read(userRepositoryProvider).saveProfile(
            UserProfile(
              uid: user.uid,
              name: trimmedName,
              email: email.trim(),
              foot: foot,
              position: position,
              age: age,
              heightCm: heightCm,
              weightKg: weightKg,
            ),
          );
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

/// 현재 로그인 사용자의 Firestore 프로필을 실시간 구독한다.
/// 미로그인 또는 문서 없음이면 null.
final currentUserProfileProvider = StreamProvider<UserProfile?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(null);
  return ref.watch(userRepositoryProvider).watchProfile(user.uid);
});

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
