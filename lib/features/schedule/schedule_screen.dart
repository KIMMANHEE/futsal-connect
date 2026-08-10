import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/schedule_repository.dart';
import '../../models/match_schedule.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import 'schedule_providers.dart';

/// 경기 일정 화면: 멤버가 확정된 경기의 일시/장소를 등록·관리한다.
class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '경기 일정'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🗓️', style: TextStyle(fontSize: 48)),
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
    final listAsync = ref.watch(clubSchedulesProvider);

    return Scaffold(
      appBar: GradientAppBar(
        title: '경기 일정',
        actions: [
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
            child: Text('일정을 불러오지 못했습니다.\n$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
        data: (items) {
          final upcoming = items.where((s) => s.isUpcoming).toList();
          final past = items.where((s) => !s.isUpcoming).toList().reversed
              .toList(); // 최근 지난 경기부터

          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🗓️', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 12),
                    const Text('등록된 경기 일정이 없어요',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text('다음 경기 일정을 등록해보세요.',
                        style: TextStyle(
                            fontSize: 13, color: palette.textSecondary)),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: '일정 등록',
                      expand: false,
                      onPressed: () => _showCreateDialog(context, ref, club.id),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (upcoming.isNotEmpty) ...[
                const SectionTitle('예정된 경기', topMargin: 0),
                for (final s in upcoming)
                  _ScheduleCard(
                    schedule: s,
                    upcoming: true,
                    canDelete: isOwner || s.createdBy == uid,
                    onDelete: () => ref
                        .read(scheduleRepositoryProvider)
                        .delete(clubId: club.id, id: s.id),
                  ),
              ],
              if (past.isNotEmpty) ...[
                const SectionTitle('지난 경기'),
                for (final s in past)
                  _ScheduleCard(
                    schedule: s,
                    upcoming: false,
                    canDelete: isOwner || s.createdBy == uid,
                    onDelete: () => ref
                        .read(scheduleRepositoryProvider)
                        .delete(clubId: club.id, id: s.id),
                  ),
              ],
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
    // 기본값: 오늘 저녁 7시.
    final now = DateTime.now();
    DateTime picked = DateTime(now.year, now.month, now.day, 19, 0);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('경기 일정 등록'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(
                      labelText: '제목', hintText: '예: 정기 경기'),
                ),
                const SizedBox(height: 4),
                // 날짜/시간 선택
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
                child: const Text('등록')),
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
        : (user.displayName ?? '멤버');
    try {
      await ref.read(scheduleRepositoryProvider).create(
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
            .showSnackBar(SnackBar(content: Text('일정 등록 실패: $e')));
      }
    }
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.schedule,
    required this.upcoming,
    required this.canDelete,
    required this.onDelete,
  });

  final MatchSchedule schedule;
  final bool upcoming;
  final bool canDelete;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Opacity(
      opacity: upcoming ? 1 : 0.6,
      child: LeftAccentContainer(
        accent: upcoming ? AppColors.accent : palette.textSecondary,
        background: palette.bgSecondary,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(schedule.dateTimeLabel,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: upcoming
                              ? AppColors.accent
                              : palette.textPrimary)),
                ),
                if (canDelete)
                  GestureDetector(
                    onTap: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('일정 삭제'),
                          content: const Text('이 경기 일정을 삭제할까요?'),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('취소')),
                            FilledButton(
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('삭제')),
                          ],
                        ),
                      );
                      if (ok == true) onDelete();
                    },
                    child: Icon(Icons.delete_outline,
                        size: 20, color: palette.textSecondary),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(schedule.title,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 14)),
            if (schedule.place.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Text('📍', style: TextStyle(fontSize: 13)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(schedule.place,
                        style: TextStyle(
                            fontSize: 13, color: palette.textSecondary)),
                  ),
                ],
              ),
            ],
            if (schedule.memo.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(schedule.memo,
                  style:
                      TextStyle(fontSize: 13, color: palette.textPrimary)),
            ],
          ],
        ),
      ),
    );
  }
}
