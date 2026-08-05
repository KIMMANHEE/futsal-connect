import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/mock/mock_data.dart';

/// 프로필 & 통계 화면 (프로토타입 `profile-screen`) — 탭6 Profile.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final user = ref.watch(currentUserProvider);
    final stats = ref.watch(playerStatsProvider);

    return Scaffold(
      appBar: const GradientAppBar(title: '프로필'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Column(
              children: [
                AppAvatar(label: user.initials, size: 80),
                const SizedBox(height: 8),
                Text(user.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 18)),
                Text(
                  '${user.position.label} • ${user.foot.label} • ${user.ageYears}세',
                  style:
                      TextStyle(fontSize: 13, color: palette.textSecondary),
                ),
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
            label: '로그아웃',
            onPressed: () => context.go('/login'),
          ),
        ],
      ),
    );
  }
}
