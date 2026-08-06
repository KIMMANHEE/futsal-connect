import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/mock/mock_data.dart';
import '../auth/auth_providers.dart';

/// 프로필 & 통계 화면 (프로토타입 `profile-screen`) — 탭6 Profile.
///
/// 헤더는 로그인한 Firebase 사용자 정보를 표시하고, 통계/최근 경기는 아직
/// 목업 데이터를 사용한다(3단계에서 Firestore로 교체 예정). 로그아웃은
/// Firebase signOut을 호출하며, 이후 화면 전환은 라우터 리다이렉트가 처리한다.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final user = ref.watch(authStateProvider).valueOrNull;
    final stats = ref.watch(playerStatsProvider);
    final loading = ref.watch(authControllerProvider).isLoading;

    final displayName =
        (user?.displayName?.isNotEmpty ?? false) ? user!.displayName! : '사용자';
    final email = user?.email ?? '';
    final initials = (displayName.length >= 2
            ? displayName.substring(0, 2)
            : displayName)
        .toUpperCase();

    return Scaffold(
      appBar: const GradientAppBar(title: '프로필'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Column(
              children: [
                AppAvatar(label: initials, size: 80),
                const SizedBox(height: 8),
                Text(displayName,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 18)),
                if (email.isNotEmpty)
                  Text(email,
                      style: TextStyle(
                          fontSize: 13, color: palette.textSecondary)),
              ],
            ),
          ),
          const SectionTitle('통계'),
          StatCard(value: '${stats.totalMatches}', label: '누적 경기'),
          StatCard(value: '${stats.totalGoals}', label: '총 득점'),
          StatCard(value: '${stats.winRate}%', label: '승률'),
          const SectionTitle('최근 경기'),
          const TeamCard(
            title: '1/8 경기',
            scoreText: '✓ 승리',
            members: ['Blue Team • 2 득점'],
            color: TeamColorToken.blue,
          ),
          const SizedBox(height: 16),
          const SecondaryButton(label: '프로필 수정'),
          const SizedBox(height: 8),
          SecondaryButton(
            label: loading ? '로그아웃 중...' : '로그아웃',
            onPressed: loading
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}
