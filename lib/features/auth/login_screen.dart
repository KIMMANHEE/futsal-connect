import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';

/// 로그인 화면 (프로토타입 `login-screen`).
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Scaffold(
      appBar: const GradientAppBar(title: '로그인', centerTitle: true),
      body: ListView(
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
          const AppTextField(
            label: '이메일',
            hint: 'your@email.com',
            initialValue: 'player@futsal.com',
            keyboardType: TextInputType.emailAddress,
          ),
          const AppTextField(
            label: '비밀번호',
            hint: '••••••••',
            initialValue: 'password123',
            obscureText: true,
          ),
          const SizedBox(height: 4),
          PrimaryButton(label: '로그인', onPressed: () => context.go('/main')),
          const SizedBox(height: 8),
          Center(
            child: Text('또는',
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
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
                  onTap: () => context.go('/profile-setup'),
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
    );
  }
}

/// 소셜 로그인 버튼 3개 (카카오/Apple/이메일). 1단계는 UI만.
class _SocialLoginRow extends StatelessWidget {
  const _SocialLoginRow();

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    Widget btn(String emoji) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            child: OutlinedButton(
              onPressed: () {},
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
