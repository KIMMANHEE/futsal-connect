import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/vote_repository.dart';
import '../../models/match_vote.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import 'vote_providers.dart';

/// 투표 화면 (프로토타입 `vote-screen`) — 탭2 Vote.
/// 현재 동호회의 경기 투표를 실시간으로 표시하고, 참여/불참/미정을 집계한다.
class VoteScreen extends ConsumerWidget {
  const VoteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '투표'),
        body: _NoClub(palette: palette),
      );
    }

    final votesAsync = ref.watch(clubVotesProvider);

    return Scaffold(
      appBar: GradientAppBar(
        title: '투표',
        actions: [
          HeaderIconButton(
            icon: '➕',
            onPressed: () => _showCreateDialog(context, ref, club.id),
          ),
        ],
      ),
      body: votesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('투표를 불러오지 못했습니다.\n$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
        data: (votes) {
          if (votes.isEmpty) {
            return _EmptyVotes(
              palette: palette,
              onCreate: () => _showCreateDialog(context, ref, club.id),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SectionTitle('${club.name} 경기 투표', topMargin: 0),
              ...votes.map((v) => _VoteCard(vote: v)),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showCreateDialog(
      BuildContext context, WidgetRef ref, String clubId) async {
    final title = TextEditingController();
    final matchInfo = TextEditingController();
    final place = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('경기 투표 만들기'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(
                    labelText: '제목', hintText: '예: 1/15 경기 개최 투표'),
              ),
              TextField(
                controller: matchInfo,
                decoration: const InputDecoration(
                    labelText: '일시', hintText: '예: 1/15 수 19:00'),
              ),
              TextField(
                controller: place,
                decoration: const InputDecoration(
                    labelText: '장소', hintText: '예: 강남 풋살장 A코트'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('만들기'),
          ),
        ],
      ),
    );

    if (ok != true) return;
    if (title.text.trim().isEmpty) return;
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;
    try {
      await ref.read(voteRepositoryProvider).createVote(
            clubId: clubId,
            title: title.text,
            matchInfo: matchInfo.text,
            place: place.text,
            createdBy: user.uid,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('투표 생성 실패: $e')));
      }
    }
  }
}

class _VoteCard extends ConsumerWidget {
  const _VoteCard({required this.vote});

  final MatchVote vote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final myChoice = uid == null ? null : vote.choiceOf(uid);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(vote.title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          if (vote.matchInfo.isNotEmpty || vote.place.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (vote.matchInfo.isNotEmpty) '📅 ${vote.matchInfo}',
                if (vote.place.isNotEmpty) '📍 ${vote.place}',
              ].join('   '),
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < VoteChoice.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _ChoiceButton(
                  choice: VoteChoice.values[i],
                  count: vote.countOf(VoteChoice.values[i]),
                  selected: myChoice == VoteChoice.values[i],
                  onTap: uid == null
                      ? null
                      : () => _respond(context, ref, uid, VoteChoice.values[i]),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _respond(BuildContext context, WidgetRef ref, String uid,
      VoteChoice choice) async {
    try {
      await ref.read(voteRepositoryProvider).respond(
            clubId: vote.clubId,
            voteId: vote.id,
            uid: uid,
            choice: choice,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('응답 실패: $e')));
      }
    }
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.choice,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final VoteChoice choice;
  final int count;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : palette.bgPrimary,
            borderRadius: BorderRadius.circular(8),
            border: selected ? null : Border.all(color: palette.border),
          ),
          child: Text(
            '${choice.label} ${choice.emoji}\n$count',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.4,
              color: selected ? Colors.white : palette.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _NoClub extends StatelessWidget {
  const _NoClub({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🏟️', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            const Text('먼저 동호회에 참여하세요',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('투표는 동호회 안에서 진행됩니다.',
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            const SizedBox(height: 16),
            PrimaryButton(
              label: '동호회로 이동',
              expand: false,
              onPressed: () => context.push('/clubs'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyVotes extends StatelessWidget {
  const _EmptyVotes({required this.palette, required this.onCreate});

  final AppPalette palette;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🗳️', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            const Text('아직 진행 중인 투표가 없어요',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('경기 투표를 만들어 멤버들에게 참여를 물어보세요.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            const SizedBox(height: 16),
            PrimaryButton(
                label: '투표 만들기', expand: false, onPressed: onCreate),
          ],
        ),
      ),
    );
  }
}
