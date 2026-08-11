import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../models/game_day.dart';
import '../club/club_providers.dart';
import 'game_day_providers.dart';
import 'match_board_screen.dart';

/// Score 탭. 현재 경기 세션의 실시간 경기 진행·승점표를 보여준다.
///
/// 팀 편성(드래프트)이 끝나 회장이 '팀 확정'을 누르면 세션 상태가 playing이 되고,
/// 여기서 회장이 두 팀·경기 시간을 정해 경기를 시작하고 스코어를 기록한다.
class ScoreTabScreen extends ConsumerWidget {
  const ScoreTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '경기 진행 · 순위'),
        body: _Prompt(
          emoji: '🏟️',
          title: '먼저 동호회에 참여하세요',
          message: '경기 진행은 동호회 경기 세션으로 이루어집니다.',
          buttonLabel: '동호회로 이동',
          onPressed: () => context.push('/clubs'),
        ),
      );
    }

    final gd = ref.watch(currentGameDayProvider);
    if (gd == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '경기 진행 · 순위'),
        body: _Prompt(
          emoji: '📋',
          title: '진행 중인 경기 세션이 없어요',
          message: '‘세션’ 탭에서 경기 세션을 만들고 출석 투표를 진행하세요.',
          buttonLabel: '경기 세션으로 이동',
          onPressed: () => context.push('/gamedays'),
        ),
      );
    }

    // 팀 편성이 끝나야(playing/done) 두 팀을 정해 경기를 시작할 수 있다.
    final ready = gd.status == GameDayStatus.playing ||
        gd.status == GameDayStatus.done;
    if (!ready) {
      return Scaffold(
        appBar: const GradientAppBar(title: '경기 진행 · 순위'),
        body: _Prompt(
          emoji: '👥',
          title: '팀 편성을 먼저 끝내세요',
          message: '‘팀편성’ 탭에서 가위바위보 드래프트를 마치고\n'
              '‘팀 확정 · 경기 시작’을 누르면 여기서 경기를 진행합니다.',
          buttonLabel: '팀 편성으로 이동',
          onPressed: () => context.go('/teams'),
          palette: palette,
        ),
      );
    }

    return MatchBoardScreen(gameDayId: gd.id);
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt({
    required this.emoji,
    required this.title,
    required this.message,
    required this.buttonLabel,
    required this.onPressed,
    this.palette,
  });

  final String emoji;
  final String title;
  final String message;
  final String buttonLabel;
  final VoidCallback onPressed;
  final AppPalette? palette;

  @override
  Widget build(BuildContext context) {
    final p = palette ?? Theme.of(context).palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: p.textSecondary)),
            const SizedBox(height: 16),
            PrimaryButton(
                label: buttonLabel, expand: false, onPressed: onPressed),
          ],
        ),
      ),
    );
  }
}
