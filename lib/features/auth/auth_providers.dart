import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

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
      final result = await _auth.signInWithCredential(credential);
      final user = result.user;
      if (user == null) return;

      // 프로필이 없으면(최초 Google 로그인) 기본 프로필을 만든다.
      final repo = ref.read(userRepositoryProvider);
      final existing = await repo.getProfiles([user.uid]);
      if (existing.isEmpty) {
        await repo.saveProfile(
          UserProfile(
            uid: user.uid,
            name: user.displayName?.trim().isNotEmpty == true
                ? user.displayName!.trim()
                : (user.email?.split('@').first ?? '사용자'),
            email: user.email ?? '',
            foot: Foot.right,
            position: Position.midfielder,
          ),
        );
      }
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
      final rawNonce = _generateNonce();
      final hashedNonce = _sha256ofString(rawNonce);

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );

      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );
      final result = await _auth.signInWithCredential(oauthCredential);
      final user = result.user;
      if (user == null) return;

      // Apple은 이름을 최초 로그인 때만 준다. 있으면 표시 이름으로 저장한다.
      final appleName = [
        appleCredential.givenName,
        appleCredential.familyName,
      ].where((s) => s != null && s.trim().isNotEmpty).join(' ').trim();
      if (appleName.isNotEmpty &&
          (user.displayName == null || user.displayName!.trim().isEmpty)) {
        await user.updateDisplayName(appleName);
      }

      // 프로필이 없으면(최초 Apple 로그인) 기본 프로필을 만든다.
      final repo = ref.read(userRepositoryProvider);
      final existing = await repo.getProfiles([user.uid]);
      if (existing.isEmpty) {
        final name = appleName.isNotEmpty
            ? appleName
            : (user.displayName?.trim().isNotEmpty == true
                ? user.displayName!.trim()
                : (user.email?.split('@').first ?? '사용자'));
        await repo.saveProfile(
          UserProfile(
            uid: user.uid,
            name: name,
            email: user.email ?? '',
            foot: Foot.right,
            position: Position.midfielder,
          ),
        );
      }
    });
  }

  /// 로그아웃. Google 캐시 계정도 함께 해제해 다음 로그인 때 계정 선택이 뜨도록 한다.
  Future<void> signOut() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      try {
        await _googleSignIn.signOut();
      } catch (_) {
        // Google로 로그인하지 않았어도 무시.
      }
      await _auth.signOut();
    });
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, void>(AuthController.new);

/// 암호학적으로 안전한 랜덤 nonce 문자열을 생성한다(Apple 로그인용).
String _generateNonce([int length = 32]) {
  const charset =
      '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._';
  final random = Random.secure();
  return List.generate(
    length,
    (_) => charset[random.nextInt(charset.length)],
  ).join();
}

/// 문자열의 SHA-256 해시를 16진수 문자열로 반환한다(Apple nonce 해싱용).
String _sha256ofString(String input) {
  final bytes = utf8.encode(input);
  return sha256.convert(bytes).toString();
}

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
