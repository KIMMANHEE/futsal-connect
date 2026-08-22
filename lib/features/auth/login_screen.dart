import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import 'auth_providers.dart';

/// 로그인 화면 (프로토타입 `login-screen`). 이메일/비밀번호 로그인.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authControllerProvider.notifier).signIn(
          email: _email.text,
          password: _password.text,
        );
    final state = ref.read(authControllerProvider);
    if (state.hasError && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authErrorMessage(state.error!))),
      );
    }
    // 성공 시 화면 전환은 라우터 리다이렉트가 처리한다.
  }

  Future<void> _googleSignIn() async {
    await ref.read(authControllerProvider.notifier).signInWithGoogle();
    final state = ref.read(authControllerProvider);
    if (state.hasError && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Google 로그인 실패: ${authErrorDetail(state.error!)}')),
      );
    }
  }

  Future<void> _appleSignIn() async {
    await ref.read(authControllerProvider.notifier).signInWithApple();
    final state = ref.read(authControllerProvider);
    if (state.hasError && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Apple 로그인 실패: ${authErrorDetail(state.error!)}'),
          duration: const Duration(seconds: 8),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final loading = ref.watch(authControllerProvider).isLoading;
    // "Apple로 로그인"은 iOS 심사 필수 항목이라 iOS에서만 노출한다.
    final showApple = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

    return Scaffold(
      appBar: const GradientAppBar(title: '로그인', centerTitle: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 8),
            const Center(child: Text('⚽', style: TextStyle(fontSize: 40))),
            const SizedBox(height: 12),
            const Center(
              child: Text('Futsal Connect',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 24),
            _EmailField(controller: _email),
            _PasswordField(controller: _password, onSubmit: _submit),
            const SizedBox(height: 4),
            PrimaryButton(
              label: loading ? '로그인 중...' : '로그인',
              onPressed: loading ? null : _submit,
            ),
            const SizedBox(height: 8),
            Center(
              child: Text('또는',
                  style:
                      TextStyle(fontSize: 13, color: palette.textSecondary)),
            ),
            const SizedBox(height: 12),
            _GoogleButton(
              loading: loading,
              onPressed: loading ? null : _googleSignIn,
            ),
            if (showApple) ...[
              const SizedBox(height: 10),
              _AppleButton(
                loading: loading,
                onPressed: loading ? null : _appleSignIn,
              ),
            ],
            const SizedBox(height: 8),
            Center(
              child: Text(
                  showApple ? '카카오 로그인은 준비 중이에요' : '카카오·Apple 로그인은 준비 중이에요',
                  style: TextStyle(fontSize: 12, color: palette.textSecondary)),
            ),
            const SizedBox(height: 16),
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                children: [
                  const Text('아직 계정이 없으신가요? ',
                      style: TextStyle(fontSize: 13)),
                  GestureDetector(
                    onTap: loading ? null : () => context.go('/profile-setup'),
                    child: const Text(
                      '회원가입',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Apple 계정 로그인 버튼(iOS 전용). Apple 브랜드 가이드에 맞춰 검정 배경 + 사과 로고.
class _AppleButton extends StatelessWidget {
  const _AppleButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: const Icon(Icons.apple, size: 22, color: Colors.white),
        label: Text(loading ? '로그인 중...' : 'Apple로 계속',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

/// 이메일 입력 (검증 포함).
class _EmailField extends StatelessWidget {
  const _EmailField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('이메일',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary)),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            style: TextStyle(fontSize: 14, color: palette.textPrimary),
            decoration: _inputDecoration(context, 'your@email.com'),
            validator: (v) {
              final value = v?.trim() ?? '';
              if (value.isEmpty) return '이메일을 입력해주세요.';
              if (!value.contains('@') || !value.contains('.')) {
                return '올바른 이메일 형식이 아닙니다.';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }
}

/// 비밀번호 입력 (검증 포함).
class _PasswordField extends StatelessWidget {
  const _PasswordField({required this.controller, required this.onSubmit});

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('비밀번호',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary)),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => onSubmit(),
            style: TextStyle(fontSize: 14, color: palette.textPrimary),
            decoration: _inputDecoration(context, '••••••••'),
            validator: (v) {
              if ((v ?? '').isEmpty) return '비밀번호를 입력해주세요.';
              return null;
            },
          ),
        ],
      ),
    );
  }
}

InputDecoration _inputDecoration(BuildContext context, String hint) {
  final palette = Theme.of(context).palette;
  return InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: palette.bgPrimary,
    contentPadding: const EdgeInsets.all(12),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: palette.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.accent),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.error),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.error),
    ),
  );
}

/// Google 계정 로그인 버튼.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: palette.bgPrimary,
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.border),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: const Text('G',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF4285F4))),
        label: Text(loading ? '로그인 중...' : 'Google 계정으로 계속',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
