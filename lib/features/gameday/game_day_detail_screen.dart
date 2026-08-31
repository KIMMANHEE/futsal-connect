import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/game_day_repository.dart';
import '../../models/game_day.dart';
import '../../models/match_vote.dart' show VoteChoice;
import '../../models/user_profile.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import '../team/team_providers.dart';
import 'game_day_providers.dart';

/// 경기 세션 상세: 출석 투표 + 참석자 명단 + 팀 수 제안 + 회장 제어(마감/팀수).
class GameDayDetailScreen extends ConsumerWidget {
  const GameDayDetailScreen({super.key, required this.gameDayId});

  final String gameDayId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);
    final gdAsync = ref.watch(gameDayProvider(gameDayId));
    final members = ref.watch(clubMembersProvider).valueOrNull ??
        const <UserProfile>[];
    final membersById = {for (final m in members) m.uid: m};
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;

    return Scaffold(
      appBar: const GradientAppBar(title: '경기 세션'),
      body: gdAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('세션을 불러오지 못했습니다.\n$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
        data: (gd) {
          if (gd == null || club == null) {
            return Center(
              child: Text('세션을 찾을 수 없어요.',
                  style: TextStyle(color: palette.textSecondary)),
            );
          }
          final myChoice = uid == null ? null : gd.choiceOf(uid);
          final canVote = gd.status == GameDayStatus.voting;
          final sug = gd.suggestion;
          final teamCount = gd.teamCount ?? sug.teamCount;
          // 세션 운영(투표 마감/재열기·팀 수 확정) 권한: 회장 또는 세션 권한자.
          final canManage = club.canManageSessions(uid);

          String nameOf(String u) =>
              membersById[u]?.name.isNotEmpty == true
                  ? membersById[u]!.name
                  : '알 수 없음';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 세션 정보
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(gd.dateTimeLabel,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 18)),
                        ),
                        Text(gd.status.label,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.accent)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(gd.title,
                        style: TextStyle(color: palette.textSecondary)),
                    if (gd.place.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('📍 ${gd.place}',
                            style: TextStyle(
                                fontSize: 13, color: palette.textSecondary)),
                      ),
                    if (gd.memo.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(gd.memo,
                            style: TextStyle(
                                fontSize: 13, color: palette.textPrimary)),
                      ),
                  ],
                ),
              ),

              // 내 출석 응답
              const SectionTitle('내 출석'),
              if (!canVote)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('투표가 마감되어 응답을 변경할 수 없어요.',
                      style: TextStyle(
                          fontSize: 12, color: palette.textSecondary)),
                ),
              Row(
                children: [
                  for (final c in VoteChoice.values) ...[
                    if (c != VoteChoice.values.first)
                      const SizedBox(width: 8),
                    Expanded(
                      child: _ChoiceButton(
                        choice: c,
                        selected: myChoice == c,
                        onTap: (!canVote || uid == null)
                            ? null
                            : () => ref
                                .read(gameDayRepositoryProvider)
                                .setAttendance(club.id, gd.id, uid, c),
                      ),
                    ),
                  ],
                ],
              ),

              // 팀 수 제안
              const SectionTitle('팀 편성 제안'),
              LeftAccentContainer(
                accent: AppColors.accent,
                background: palette.bgSecondary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('참석 ${gd.joinCount}명 → 제안: $teamCount팀',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(sug.note,
                        style: TextStyle(
                            fontSize: 13, color: palette.textSecondary)),
                    if (canManage) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text('팀 수 확정: ',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: palette.textSecondary)),
                          const SizedBox(width: 4),
                          for (final n in [2, 3]) ...[
                            if (n != 2) const SizedBox(width: 8),
                            ChoiceChip(
                              label: Text('$n팀'),
                              selected: teamCount == n,
                              onSelected: (_) => ref
                                  .read(gameDayRepositoryProvider)
                                  .setTeamCount(club.id, gd.id, n),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              // 참석자 명단
              const SectionTitle('참석 명단'),
              _NameList(
                title: '참석',
                emoji: '👍',
                color: AppColors.success,
                names: gd.attendeeUids.map(nameOf).toList(),
              ),
              _NameList(
                title: '불참',
                emoji: '👎',
                color: AppColors.error,
                names: gd.attendance.entries
                    .where((e) => e.value == VoteChoice.absent.name)
                    .map((e) => nameOf(e.key))
                    .toList(),
              ),
              _NameList(
                title: '미정',
                emoji: '🤷',
                color: AppColors.warning,
                names: gd.attendance.entries
                    .where((e) => e.value == VoteChoice.undecided.name)
                    .map((e) => nameOf(e.key))
                    .toList(),
              ),

              // 세션 운영 제어 & 다음 단계
              if (canManage) ...[
                const SectionTitle('진행'),
                if (gd.status == GameDayStatus.voting)
                  PrimaryButton(
                    label: '투표 마감하고 인원 확정',
                    onPressed: () => ref
                        .read(gameDayRepositoryProvider)
                        .updateStatus(
                            club.id, gd.id, GameDayStatus.locked),
                  )
                else if (gd.status == GameDayStatus.locked)
                  SecondaryButton(
                    label: '투표 다시 열기',
                    onPressed: () => ref
                        .read(gameDayRepositoryProvider)
                        .updateStatus(
                            club.id, gd.id, GameDayStatus.voting),
                  ),
              ],
              const SizedBox(height: 8),
              // 경기 진행 · 순위 (팀 확정 후)
              if (gd.status == GameDayStatus.playing ||
                  gd.status == GameDayStatus.done) ...[
                PrimaryButton(
                  label: '경기 진행 · 순위',
                  onPressed: () => context.push('/gameday/${gd.id}/play'),
                ),
                const SizedBox(height: 8),
                SecondaryButton(
                  label: '구장비 정산',
                  onPressed: () => context.push('/gameday/${gd.id}/settle'),
                ),
                const SizedBox(height: 8),
              ],
              // 팀 편성 드래프트 진입(투표 마감 후)
              if (gd.status != GameDayStatus.voting)
                SecondaryButton(
                  label: gd.draft == null ? '가위바위보 팀 편성 시작' : '팀 편성 보기',
                  onPressed: () => context.push('/gameday/${gd.id}/draft'),
                )
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.bgSecondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Text('🧩', style: TextStyle(fontSize: 20)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '투표를 마감하면 가위바위보 팀 편성으로 넘어갈 수 있어요.',
                          style: TextStyle(
                              fontSize: 12, color: palette.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  final VoteChoice choice;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final color = selected ? AppColors.accent : palette.bgSecondary;
    final fg = selected ? Colors.white : palette.textPrimary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: selected ? AppColors.accent : palette.border),
        ),
        child: Text('${choice.emoji} ${choice.label}',
            style: TextStyle(
                fontWeight: FontWeight.w600, fontSize: 14, color: fg)),
      ),
    );
  }
}

class _NameList extends StatelessWidget {
  const _NameList({
    required this.title,
    required this.emoji,
    required this.color,
    required this.names,
  });

  final String title;
  final String emoji;
  final Color color;
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$emoji $title ${names.length}명',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: color)),
          if (names.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(names.join(', '),
                  style: TextStyle(
                      fontSize: 13, color: palette.textSecondary)),
            ),
        ],
      ),
    );
  }
}
