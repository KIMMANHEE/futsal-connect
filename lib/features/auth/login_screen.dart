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

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final loading = ref.watch(authControllerProvider).isLoading;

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
            const _SocialLoginRow(),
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

/// 소셜 로그인 버튼 3개 (카카오/Apple/이메일). 다음 단계에서 연동 예정.
class _SocialLoginRow extends StatelessWidget {
  const _SocialLoginRow();

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    Widget btn(String emoji) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            child: OutlinedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('소셜 로그인은 다음 단계에서 지원 예정입니다.')),
                );
              },
              style: OutlinedButton.styleFrom(
                backgroundColor: palette.bgSecondary,
                side: BorderSide(color: palette.border),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 20)),
            ),
          ),
        );
    return Row(children: [btn('🔶'), btn('🍎'), btn('📧')]);
  }
}
