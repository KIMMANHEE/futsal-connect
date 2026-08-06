import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/widgets.dart';
import '../../data/mock/mock_data.dart';
import '../club/club_providers.dart';

/// 메인 대시보드 (프로토타입 `main-screen`) — 탭1 Home.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final match = ref.watch(recentMatchProvider);
    final themeMode = ref.watch(themeModeProvider);
    final club = ref.watch(currentClubProvider);

    return Scaffold(
      appBar: GradientAppBar(
        title: 'Home',
        actions: [
          HeaderIconButton(
            icon: '🏟️',
            onPressed: () => context.push('/clubs'),
          ),
          HeaderIconButton(
            icon: themeMode == ThemeMode.dark ? '☀️' : '🌙',
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
          const HeaderIconButton(icon: '🔔'),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 현재 동호회 상태
          if (club == null)
            AppCard(
              onTap: () => context.push('/clubs'),
              child: Row(
                children: [
                  const Text('🏟️', style: TextStyle(fontSize: 28)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('동호회에 참여하세요',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        Text('만들거나 초대 코드로 가입하기',
                            style: TextStyle(
                                fontSize: 13, color: palette.textSecondary)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            )
          else
            AppCard(
              onTap: () => context.push('/clubs'),
              child: Row(
                children: [
                  const Text('🏟️', style: TextStyle(fontSize: 28)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(club.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 16)),
                        Text('멤버 ${club.memberCount}명',
                            style: TextStyle(
                                fontSize: 13, color: palette.textSecondary)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          const SizedBox(height: 4),
          // 다음 경기 배너
          GestureDetector(
            onTap: () => context.go('/vote'),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: AppColors.headerGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('다음 경기',
                      style: TextStyle(fontSize: 13, color: Colors.white70)),
                  SizedBox(height: 4),
                  Text('2025.01.15 19:00',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  SizedBox(height: 4),
                  Text('강남 풋살장 A코트',
                      style: TextStyle(fontSize: 13, color: Colors.white70)),
                ],
              ),
            ),
          ),
          const SectionTitle('진행 중인 투표'),
          LeftAccentContainer(
            accent: AppColors.accent,
            background: palette.bgSecondary,
            radius: 8,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1/15 경기 개최 투표',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text('참여 18명 / 총 25명',
                    style:
                        TextStyle(fontSize: 13, color: palette.textSecondary)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _voteChip(context, '참여 👍', AppColors.accent, () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('참여 완료!')),
                      );
                    }),
                    const SizedBox(width: 8),
                    _voteChip(context, '불참 👎', palette.bgPrimary, null),
                    const SizedBox(width: 8),
                    _voteChip(context, '미정 🤷', palette.bgPrimary, null),
                  ],
                ),
              ],
            ),
          ),
          const SectionTitle('팀 구성'),
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Text('👥', style: TextStyle(fontSize: 32)),
                const SizedBox(height: 8),
                const Text('팀 구성 시작하기',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                SecondaryButton(
                  label: '선호도 설정',
                  onPressed: () => context.go('/teams'),
                ),
              ],
            ),
          ),
          const SectionTitle('최근 경기'),
          TeamCard(
            title: match.title,
            scoreText: match.scoreLine,
            members: match.ranking,
            color: TeamColorToken.blue,
          ),
        ],
      ),
    );
  }

  Widget _voteChip(
      BuildContext context, String label, Color bg, VoidCallback? onTap) {
    final palette = Theme.of(context).palette;
    final isPrimary = bg == AppColors.accent;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: isPrimary ? null : Border.all(color: palette.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isPrimary ? Colors.white : palette.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
