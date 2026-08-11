import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/game_day_repository.dart';
import '../../models/game_day.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import 'game_day_providers.dart';

/// 경기 세션 목록 화면. 회장이 세션을 만들고, 회원이 눌러 출석 투표한다.
class GameDayScreen extends ConsumerWidget {
  const GameDayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '경기 세션'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('⚽', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 12),
                const Text('먼저 동호회에 참여하세요',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 16),
                PrimaryButton(
                    label: '동호회로 이동',
                    expand: false,
                    onPressed: () => context.push('/clubs')),
              ],
            ),
          ),
        ),
      );
    }

    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final isOwner = uid != null && uid == club.ownerUid;
    // 세션 생성 권한: 회장 또는 회장이 권한을 부여한 멤버.
    final canManage = club.canManageSessions(uid);
    final listAsync = ref.watch(clubGameDaysProvider);

    return Scaffold(
      appBar: GradientAppBar(
        title: '경기 세션',
        actions: [
          if (canManage)
            HeaderIconButton(
              icon: '➕',
              onPressed: () => _showCreateDialog(context, ref, club.id),
            ),
        ],
      ),
      body: listAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('세션을 불러오지 못했습니다.\n$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('⚽', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 12),
                    const Text('아직 경기 세션이 없어요',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text(canManage ? '이번 주 경기 세션을 만들어보세요.' : '세션이 만들어지면 여기서 출석 투표를 해요.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13, color: palette.textSecondary)),
                    if (canManage) ...[
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: '세션 만들기',
                        expand: false,
                        onPressed: () =>
                            _showCreateDialog(context, ref, club.id),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final g in items)
                _GameDayCard(
                  gameDay: g,
                  myUid: uid,
                  canDelete: isOwner || g.createdBy == uid,
                  onTap: () => context.push('/gameday/${g.id}'),
                  onDelete: () => ref
                      .read(gameDayRepositoryProvider)
                      .delete(club.id, g.id),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showCreateDialog(
      BuildContext context, WidgetRef ref, String clubId) async {
    final title = TextEditingController(text: '정기 경기');
    final place = TextEditingController();
    final memo = TextEditingController();
    final now = DateTime.now();
    DateTime picked = DateTime(now.year, now.month, now.day, 21, 0);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('경기 세션 만들기'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: '제목'),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.event, size: 18),
                          label: Text(
                              '${picked.year}.${picked.month.toString().padLeft(2, '0')}.${picked.day.toString().padLeft(2, '0')}'),
                          onPressed: () async {
                            final d = await showDatePicker(
                              context: ctx,
                              initialDate: picked,
                              firstDate: DateTime(now.year - 1),
                              lastDate: DateTime(now.year + 2),
                            );
                            if (d != null) {
                              setState(() => picked = DateTime(d.year, d.month,
                                  d.day, picked.hour, picked.minute));
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.schedule, size: 18),
                          label: Text(
                              '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}'),
                          onPressed: () async {
                            final t = await showTimePicker(
                              context: ctx,
                              initialTime: TimeOfDay(
                                  hour: picked.hour, minute: picked.minute),
                            );
                            if (t != null) {
                              setState(() => picked = DateTime(picked.year,
                                  picked.month, picked.day, t.hour, t.minute));
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                TextField(
                  controller: place,
                  decoration: const InputDecoration(
                      labelText: '장소', hintText: '예: 강남 풋살장 A코트'),
                ),
                TextField(
                  controller: memo,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      labelText: '메모(선택)', alignLabelWithHint: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('취소')),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('만들기')),
          ],
        ),
      ),
    );

    if (ok != true || title.text.trim().isEmpty) return;
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    final name = (profile?.name.isNotEmpty ?? false)
        ? profile!.name
        : (user.displayName ?? '회장');
    try {
      await ref.read(gameDayRepositoryProvider).create(
            clubId: clubId,
            title: title.text,
            dateTime: picked,
            place: place.text,
            memo: memo.text,
            createdBy: user.uid,
            createdByName: name,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('세션 생성 실패: $e')));
      }
    }
  }
}

class _GameDayCard extends StatelessWidget {
  const _GameDayCard({
    required this.gameDay,
    required this.myUid,
    required this.canDelete,
    required this.onTap,
    required this.onDelete,
  });

  final GameDay gameDay;
  final String? myUid;
  final bool canDelete;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final upcoming = gameDay.isUpcoming;
    final myChoice = myUid == null ? null : gameDay.choiceOf(myUid!);
    return Opacity(
      opacity: upcoming ? 1 : 0.65,
      child: LeftAccentContainer(
        accent: upcoming ? AppColors.accent : palette.textSecondary,
        background: palette.bgSecondary,
        padding: const EdgeInsets.all(14),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(gameDay.dateTimeLabel,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: upcoming
                                ? AppColors.accent
                                : palette.textPrimary)),
                  ),
                  _StatusChip(status: gameDay.status),
                  if (canDelete)
                    GestureDetector(
                      onTap: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('세션 삭제'),
                            content: const Text('이 경기 세션을 삭제할까요?'),
                            actions: [
                              TextButton(
                                  onPressed: () =>
                                      Navigator.of(ctx).pop(false),
                                  child: const Text('취소')),
                              FilledButton(
                                  onPressed: () => Navigator.of(ctx).pop(true),
                                  child: const Text('삭제')),
                            ],
                          ),
                        );
                        if (ok == true) onDelete();
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Icon(Icons.delete_outline,
                            size: 20, color: palette.textSecondary),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(gameDay.title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text('참석 ${gameDay.joinCount}명',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success)),
                  const SizedBox(width: 12),
                  if (myChoice != null)
                    Text('내 응답: ${myChoice.emoji} ${myChoice.label}',
                        style: TextStyle(
                            fontSize: 12, color: palette.textSecondary))
                  else
                    Text('미응답 · 눌러서 투표',
                        style: TextStyle(
                            fontSize: 12, color: palette.textSecondary)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final GameDayStatus status;

  @override
  Widget build(BuildContext context) {
    Color c;
    switch (status) {
      case GameDayStatus.voting:
        c = AppColors.accent;
        break;
      case GameDayStatus.locked:
        c = AppColors.warning;
        break;
      case GameDayStatus.drafting:
        c = const Color(0xFF7E57C2);
        break;
      case GameDayStatus.playing:
        c = AppColors.success;
        break;
      case GameDayStatus.done:
        c = const Color(0xFF9E9E9E);
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0x22000000),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c),
      ),
      child: Text(status.label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, color: c)),
    );
  }
}
