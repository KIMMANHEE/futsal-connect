import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/club_repository.dart';
import '../../models/club.dart';
import '../auth/auth_providers.dart';
import 'club_providers.dart';

/// 동호회 관리 화면: 내 동호회 목록, 생성, 초대 코드 가입, 현재 동호회 선택.
class ClubScreen extends ConsumerWidget {
  const ClubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final clubsAsync = ref.watch(myClubsProvider);
    final current = ref.watch(currentClubProvider);

    return Scaffold(
      appBar: const GradientAppBar(title: '동호회'),
      body: clubsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('동호회를 불러오지 못했습니다.\n$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
        data: (clubs) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (clubs.isEmpty)
              _EmptyState(palette: palette)
            else ...[
              const SectionTitle('내 동호회', topMargin: 0),
              ...clubs.map((c) => _ClubTile(
                    club: c,
                    isCurrent: current?.id == c.id,
                    onSelect: () => ref
                        .read(selectedClubIdProvider.notifier)
                        .state = c.id,
                  )),
              if (current != null) ...[
                const SizedBox(height: 4),
                SecondaryButton(
                  label: '${current.name} 상세 · 멤버 보기',
                  onPressed: () => context.push('/club-detail'),
                ),
              ],
            ],
            const SizedBox(height: 20),
            PrimaryButton(
              label: '동호회 만들기',
              onPressed: () => _showCreateDialog(context, ref),
            ),
            const SizedBox(height: 8),
            SecondaryButton(
              label: '초대 코드로 가입',
              onPressed: () => _showJoinDialog(context, ref),
            ),
            const SizedBox(height: 8),
            SecondaryButton(
              label: 'QR 스캔으로 가입',
              onPressed: () => context.push('/scan-join'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => _InputDialog(
        title: '동호회 만들기',
        label: '동호회 이름',
        hint: '예: 수요풋살',
        controller: controller,
        confirmLabel: '만들기',
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;
    try {
      final club = await ref
          .read(clubRepositoryProvider)
          .createClub(name: name, ownerUid: user.uid);
      ref.read(selectedClubIdProvider.notifier).state = club.id;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${club.name}" 동호회를 만들었어요. 초대코드 ${club.inviteCode}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('동호회 생성 실패: $e')));
      }
    }
  }

  Future<void> _showJoinDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => _InputDialog(
        title: '초대 코드로 가입',
        label: '초대 코드',
        hint: '예: ABC123',
        controller: controller,
        confirmLabel: '가입',
        capitalization: TextCapitalization.characters,
      ),
    );
    if (code == null || code.trim().isEmpty) return;
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;
    try {
      final club = await ref
          .read(clubRepositoryProvider)
          .joinByInviteCode(code: code, uid: user.uid);
      ref.read(selectedClubIdProvider.notifier).state = club.id;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${club.name}" 동호회에 가입했어요.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Text('🏟️', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          const Text('아직 가입한 동호회가 없어요',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('동호회를 만들거나 초대 코드로 가입해보세요.',
              style: TextStyle(fontSize: 13, color: palette.textSecondary)),
        ],
      ),
    );
  }
}

class _ClubTile extends StatelessWidget {
  const _ClubTile({
    required this.club,
    required this.isCurrent,
    required this.onSelect,
  });

  final Club club;
  final bool isCurrent;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return AppCard(
      onTap: onSelect,
      leftBorderColor: isCurrent ? AppColors.accent : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(club.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 16)),
              ),
              if (isCurrent)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text('현재',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text('멤버 ${club.memberCount}명',
              style: TextStyle(fontSize: 13, color: palette.textSecondary)),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('초대코드 ',
                  style:
                      TextStyle(fontSize: 13, color: palette.textSecondary)),
              SelectableText(
                club.inviteCode,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 18),
                tooltip: '초대코드 복사',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: club.inviteCode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('초대코드를 복사했어요.')),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 이름/코드 입력용 공용 다이얼로그. 확인 시 입력값을 pop으로 반환한다.
class _InputDialog extends StatelessWidget {
  const _InputDialog({
    required this.title,
    required this.label,
    required this.controller,
    required this.confirmLabel,
    this.hint,
    this.capitalization = TextCapitalization.none,
  });

  final String title;
  final String label;
  final TextEditingController controller;
  final String confirmLabel;
  final String? hint;
  final TextCapitalization capitalization;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: capitalization,
        decoration: InputDecoration(labelText: label, hintText: hint),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}
