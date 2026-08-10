import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../models/game_day.dart';
import '../club/club_providers.dart';
import 'draft_screen.dart';
import 'game_day_providers.dart';

/// 팀편성 탭. 현재 경기 세션의 참석자를 대상으로 가위바위보 드래프트를 진행한다.
///
/// 별도의 인원 선택/무작위 섞기 없이, 출석 투표로 확정된 참석자 리스트에서
/// 주장이 직접 팀원을 뽑는다(정렬·프로필 사진은 [DraftScreen] 참고).
class TeamsTabScreen extends ConsumerWidget {
  const TeamsTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '팀 편성'),
        body: _Prompt(
          emoji: '🏟️',
          title: '먼저 동호회에 참여하세요',
          message: '팀 편성은 동호회 경기 세션으로 진행됩니다.',
          buttonLabel: '동호회로 이동',
          onPressed: () => context.push('/clubs'),
        ),
      );
    }

    final gd = ref.watch(currentGameDayProvider);
    if (gd == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '팀 편성'),
        body: _Prompt(
          emoji: '📋',
          title: '진행 중인 경기 세션이 없어요',
          message: '‘세션’ 탭에서 경기 세션을 만들고 출석 투표를 진행하세요.',
          buttonLabel: '경기 세션으로 이동',
          onPressed: () => context.push('/gamedays'),
        ),
      );
    }

    if (gd.status == GameDayStatus.voting) {
      return Scaffold(
        appBar: const GradientAppBar(title: '팀 편성'),
        body: _Prompt(
          emoji: '🗳️',
          title: '출석 투표 진행 중',
          message: '투표를 마감해 참석 인원을 확정하면\n가위바위보 팀 편성을 시작할 수 있어요.',
          buttonLabel: '세션 열기',
          onPressed: () => context.push('/gameday/${gd.id}'),
          palette: palette,
        ),
      );
    }

    // 투표 마감(locked) 이후: 세션 드래프트를 그대로 보여준다.
    return DraftScreen(gameDayId: gd.id);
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
