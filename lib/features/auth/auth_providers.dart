import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/fcm/fcm_service.dart';
import '../../data/user_repository.dart';
import '../../models/models.dart';
import '../../models/user_profile.dart';

/// 인증 관련 Riverpod provider 및 컨트롤러.
///
/// 2단계: 이메일/비밀번호 로그인·회원가입·로그아웃을 Firebase Auth로 처리한다.
/// (Google/Apple/카카오는 다음 단계에서 추가)

/// Firebase 프로젝트의 웹 OAuth 클라이언트 ID(google-services.json의 client_type 3).
///
/// Android에서 Google 로그인 시 이 ID를 serverClientId로 넘겨야 idToken이 채워지고,
/// Firebase signInWithCredential이 성공한다. google-services.json에 앱 항목이 여러 개
/// 있을 때 default_web_client_id가 제대로 잡히지 않아 idToken이 null이 되는 문제를
/// 막기 위해 명시적으로 지정한다.
const String _googleWebClientId =
    '924489131639-gbkuc53855l8cpbog51j5mcu6n9ai0jc.apps.googleusercontent.com';

/// serverClientId를 명시한 GoogleSignIn 공유 인스턴스.
final GoogleSignIn _googleSignIn = GoogleSignIn(serverClientId: _googleWebClientId);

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

  /// Google 계정으로 로그인. 최초 로그인 시 Firestore 프로필을 자동 생성한다.
  Future<void> signInWithGoogle() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return; // 사용자가 취소함
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await _auth.signInWithCredential(credential);
      // 최초 로그인(프로필 문서 없음)이면 라우터 게이트가 프로필 입력 화면으로
      // 보낸다. 프로필 생성은 그 화면에서 사용자 입력으로 처리한다.
    });
  }

  /// Apple 계정으로 로그인. iOS 심사 지침(4.8)상 Google 등 소셜 로그인을 제공하면
  /// "Apple로 로그인"도 함께 제공해야 하므로 iOS에서 노출한다.
  ///
  /// Firebase의 Apple 공급자는 재생(replay) 공격 방지를 위해 nonce를 요구한다.
  /// 원본 nonce의 SHA-256 해시를 Apple 요청에 넘기고, 원본(rawNonce)을 Firebase
  /// credential에 넘겨 서버가 대조하도록 한다. 이름/이메일은 최초 로그인 때만
  /// 내려오므로, 그때 받은 값으로 프로필을 만든다.
  Future<void> signInWithApple() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      // Firebase가 관리하는 네이티브 Apple 로그인 플로우를 사용한다.
      //
      // 수동 방식(getAppleIDCredential로 토큰을 받아 OAuthProvider.credential로
      // Firebase에 넘기기)은 번들 ID·공급자·nonce 코드가 모두 정상인데도
      // 'Invalid OAuth response from apple.com'(invalid-credential)로 실패하는
      // 사례가 있다. signInWithProvider는 nonce 생성·토큰 교환을 Firebase iOS
      // SDK가 내부에서 처리하므로 수동 플로우의 미세한 불일치를 없앤다.
      // iOS 네이티브 Apple 시트는 동일하게 뜬다.
      final provider = AppleAuthProvider()
        ..addScope('email')
        ..addScope('name');
      await _auth.signInWithProvider(provider);
      // 최초 로그인(프로필 문서 없음)이면 라우터 게이트가 프로필 입력 화면으로
      // 보낸다. Apple이 최초 1회 제공한 이름은 user.displayName 에 담기므로
      // 프로필 입력 화면의 이름 기본값으로 사용한다.
    });
  }

  /// 로그아웃. Google 캐시 계정도 함께 해제해 다음 로그인 때 계정 선택이 뜨도록 한다.
  Future<void> signOut() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      // 이 기기의 FCM 토큰을 사용자 문서에서 제거한다. 그래야 로그아웃 후
      // 다른 계정으로 로그인해도 옛 계정에 이 기기 토큰이 남아 알림이 잘못
      // 가는 일이 없다.
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        await ref.read(fcmServiceProvider).clearForUser(uid);
      }
      try {
        await _googleSignIn.signOut();
      } catch (_) {
        // Google로 로그인하지 않았어도 무시.
      }
      await _auth.signOut();
    });
  }

  /// 회원 탈퇴. Firestore 사용자 데이터를 지운 뒤 Firebase 계정을 삭제한다.
  ///
  /// Apple 심사 지침 5.1.1(v): 계정을 만들 수 있는 앱은 앱 내 계정 삭제도
  /// 제공해야 한다. 계정 삭제는 보안상 최근 로그인을 요구할 수 있어
  /// (`requires-recent-login`) 재인증 후 다시 시도한다. 이메일 사용자의
  /// 재인증에는 [password]가 필요하다.
  ///
  /// 삭제 성공 시 authStateChanges가 로그아웃으로 바뀌어 라우터가 로그인
  /// 화면으로 보낸다.
  Future<void> deleteAccount({String? password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final user = _auth.currentUser;
      if (user == null) return;
      final uid = user.uid;

      // 1) 신원 재확인(재인증). 계정 삭제는 최근 로그인을 요구하므로 먼저
      //    재인증한다. 취소/실패 시 여기서 중단되어 아무것도 삭제되지 않는다.
      await _reauthenticate(user, password: password);
      // 2) 인증된 상태에서 Firestore 사용자 데이터를 삭제한다(본인만 가능).
      await ref.read(userRepositoryProvider).deleteUserData(uid);
      // 3) Firebase 계정 삭제.
      await user.delete();
      // 4) 소셜 캐시 정리(있으면).
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    });
  }

  /// 계정 삭제용 재인증. 로그인 수단에 맞춰 재인증한다.
  Future<void> _reauthenticate(User user, {String? password}) async {
    final providers = user.providerData.map((p) => p.providerId).toSet();
    if (providers.contains('google.com')) {
      final gUser = await _googleSignIn.signIn();
      if (gUser == null) {
        throw FirebaseAuthException(
            code: 'reauth-cancelled', message: '재인증이 취소되었습니다.');
      }
      final gAuth = await gUser.authentication;
      final cred = GoogleAuthProvider.credential(
        accessToken: gAuth.accessToken,
        idToken: gAuth.idToken,
      );
      await user.reauthenticateWithCredential(cred);
    } else if (providers.contains('apple.com')) {
      await user.reauthenticateWithProvider(AppleAuthProvider());
    } else if (providers.contains('password')) {
      final email = user.email;
      if (email == null || password == null || password.isEmpty) {
        throw FirebaseAuthException(
            code: 'reauth-password-required', message: '비밀번호 확인이 필요합니다.');
      }
      final cred =
          EmailAuthProvider.credential(email: email, password: password);
      await user.reauthenticateWithCredential(cred);
    } else {
      throw FirebaseAuthException(
          code: 'reauth-unsupported', message: '재인증을 지원하지 않는 로그인 방식입니다.');
    }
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

/// 소셜 로그인(Apple·Google) 진단용 메시지.
///
/// 이메일 로그인은 사용자 친화적 문구가 맞지만, 소셜 로그인은 실패 원인이
/// 콘솔 설정(nonce·audience·프로젝트 불일치 등)인 경우가 많다. 그때
/// `invalid-credential`을 "이메일/비밀번호 오류"로 뭉개면 진짜 원인이
/// 가려지므로, FirebaseAuthException의 원본 코드와 메시지를 그대로 노출한다.
String authErrorDetail(Object error) {
  if (error is FirebaseAuthException) {
    final msg = error.message;
    return (msg != null && msg.trim().isNotEmpty)
        ? '[${error.code}] ${msg.trim()}'
        : '[${error.code}]';
  }
  return error.toString();
}
