import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/announcement_repository.dart';
import '../../models/announcement.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import 'announcement_providers.dart';

/// 공지사항 화면: 회장이 공지를 작성/삭제하고 멤버가 읽는다.
class AnnouncementScreen extends ConsumerWidget {
  const AnnouncementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '공지사항'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🏟️', style: TextStyle(fontSize: 48)),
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
    final listAsync = ref.watch(clubAnnouncementsProvider);

    return Scaffold(
      appBar: GradientAppBar(
        title: '공지사항',
        actions: [
          if (isOwner)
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
            child: Text('공지를 불러오지 못했습니다.\n$e',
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
                    const Text('📢', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 12),
                    const Text('아직 공지가 없어요',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text(isOwner ? '첫 공지를 올려보세요.' : '회장님이 공지를 올리면 여기에 표시됩니다.',
                        style: TextStyle(
                            fontSize: 13, color: palette.textSecondary)),
                    if (isOwner) ...[
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: '공지 작성',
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
              for (final a in items)
                _AnnouncementCard(
                  announcement: a,
                  canDelete: isOwner,
                  onDelete: () => ref
                      .read(announcementRepositoryProvider)
                      .delete(clubId: club.id, id: a.id),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showCreateDialog(
      BuildContext context, WidgetRef ref, String clubId) async {
    final title = TextEditingController();
    final body = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('공지 작성'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(
                    labelText: '제목', hintText: '예: 1월 정기모임 안내'),
              ),
              TextField(
                controller: body,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                    labelText: '내용', alignLabelWithHint: true),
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
    );
    if (ok != true || title.text.trim().isEmpty) return;
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    final name = (profile?.name.isNotEmpty ?? false)
        ? profile!.name
        : (user.displayName ?? '회장');
    try {
      await ref.read(announcementRepositoryProvider).create(
            clubId: clubId,
            title: title.text,
            body: body.text,
            createdBy: user.uid,
            createdByName: name,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('공지 등록 실패: $e')));
      }
    }
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({
    required this.announcement,
    required this.canDelete,
    required this.onDelete,
  });

  final Announcement announcement;
  final bool canDelete;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(announcement.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              if (canDelete)
                GestureDetector(
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('공지 삭제'),
                        content: const Text('이 공지를 삭제할까요?'),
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
          if (announcement.body.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(announcement.body,
                style: TextStyle(fontSize: 14, color: palette.textPrimary)),
          ],
          const SizedBox(height: 10),
          Text(
            [
              if (announcement.createdByName.isNotEmpty)
                announcement.createdByName,
              if (announcement.dateLabel.isNotEmpty) announcement.dateLabel,
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
        ],
      ),
    );
  }
}
