import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/widgets.dart';
import '../../models/game_match.dart';
import '../announcement/announcement_providers.dart';
import '../club/club_providers.dart';
import '../gameday/game_day_providers.dart';
import '../schedule/schedule_providers.dart';

/// 메인 대시보드 (프로토타입 `main-screen`) — 탭1 Home.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final themeMode = ref.watch(themeModeProvider);
    final club = ref.watch(currentClubProvider);
    final currentGameDay = ref.watch(currentGameDayProvider);
    final nextSchedule = ref.watch(nextScheduleProvider);
    final latestNotice = ref.watch(latestAnnouncementProvider);
    // 최근 경기: 현재 세션에서 종료된 마지막 경기.
    final gdMatches = currentGameDay == null
        ? const <GameMatch>[]
        : (ref.watch(gameMatchesProvider(currentGameDay.id)).valueOrNull ??
            const <GameMatch>[]);
    final finishedMatches = gdMatches.where((m) => !m.playing).toList();
    final latestMatch = finishedMatches.isEmpty ? null : finishedMatches.last;

    return Scaffold(
      appBar: GradientAppBar(
        title: 'Home',
        actions: [
          HeaderIconButton(
            icon: '🏟️',
            onPressed: () => context.push('/clubs'),
          ),
          HeaderIconButton(
            icon: '🗓️',
            onPressed: () => context.push('/schedules'),
          ),
          HeaderIconButton(
            icon: '💰',
            onPressed: () => context.push('/settlements'),
          ),
          HeaderIconButton(
            icon: themeMode == ThemeMode.dark ? '☀️' : '🌙',
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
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
          // 공지사항 (최신 1건)
          if (club != null)
            AppCard(
              onTap: () => context.push('/announcements'),
              child: Row(
                children: [
                  const Text('📢', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: latestNotice == null
                        ? Text('공지사항',
                            style: TextStyle(
                                fontSize: 14, color: palette.textSecondary))
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('공지 · ${latestNotice.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              if (latestNotice.body.isNotEmpty)
                                Text(latestNotice.body,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: palette.textSecondary)),
                            ],
                          ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          // 다음 경기 배너: 경기 세션 > 등록 일정 순으로 표시.
          if (currentGameDay != null)
            _NextMatchBanner(
              onTap: () => context.push('/gameday/${currentGameDay.id}'),
              headline: currentGameDay.dateTimeLabel,
              place: currentGameDay.place.isNotEmpty
                  ? '${currentGameDay.place} · 참석 ${currentGameDay.joinCount}명'
                  : '참석 ${currentGameDay.joinCount}명 · ${currentGameDay.status.label}',
            )
          else if (nextSchedule != null)
            _NextMatchBanner(
              onTap: () => context.push('/schedules'),
              headline: nextSchedule.dateTimeLabel,
              place: nextSchedule.place,
            ),
          // 월 회비 진입
          if (club != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AppCard(
                onTap: () => context.push('/dues'),
                child: Row(
                  children: [
                    const Text('💳', style: TextStyle(fontSize: 22)),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('월 회비',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          const SectionTitle('최근 경기'),
          if (latestMatch == null)
            AppCard(
              onTap: () => context.go('/scoring'),
              child: Row(
                children: [
                  Expanded(
                    child: Text('아직 경기 결과가 없어요',
                        style: TextStyle(
                            fontSize: 14, color: palette.textSecondary)),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            )
          else
            _RecentMatchCard(
              match: latestMatch,
              onTap: () => context.go('/scoring'),
            ),
        ],
      ),
    );
  }
}

/// 대시보드 상단의 "다음 경기" 그라데이션 배너.
class _NextMatchBanner extends StatelessWidget {
  const _NextMatchBanner({
    required this.onTap,
    required this.headline,
    required this.place,
  });

  final VoidCallback onTap;
  final String headline;
  final String place;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: AppColors.headerGradient,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('다음 경기',
                style: TextStyle(fontSize: 13, color: Colors.white70)),
            const SizedBox(height: 4),
            Text(headline,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
            if (place.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(place,
                  style: const TextStyle(fontSize: 13, color: Colors.white70)),
            ],
          ],
        ),
      ),
    );
  }
}

/// 대시보드 "최근 경기": 현재 세션의 마지막 종료 경기 결과 카드.
class _RecentMatchCard extends StatelessWidget {
  const _RecentMatchCard({required this.match, required this.onTap});

  final GameMatch match;
  final VoidCallback onTap;

  static const _ko = {'blue': '블루', 'yellow': '옐로', 'red': '레드'};

  static TeamColorToken _token(String c) => TeamColorToken.values
      .firstWhere((t) => t.name == c, orElse: () => TeamColorToken.blue);

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final a = match.scoreA;
    final b = match.scoreB;
    final ca = AppColors.ofTeam(_token(match.teamA));
    final cb = AppColors.ofTeam(_token(match.teamB));

    String result;
    Color resultColor;
    if (a > b) {
      result = '${_ko[match.teamA]} 승';
      resultColor = ca;
    } else if (a < b) {
      result = '${_ko[match.teamB]} 승';
      resultColor = cb;
    } else {
      result = '무승부';
      resultColor = palette.textSecondary;
    }

    return GestureDetector(
      onTap: onTap,
      child: LeftAccentContainer(
        accent: a == b ? palette.border : resultColor,
        background: palette.bgSecondary,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '${_ko[match.teamA]} $a',
                      style: TextStyle(fontWeight: FontWeight.w700, color: ca)),
                  const TextSpan(
                      text: '  :  ',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  TextSpan(
                      text: '$b ${_ko[match.teamB]}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: cb)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(result,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: resultColor)),
          ],
        ),
      ),
    );
  }
}
