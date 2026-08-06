import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/settlement_repository.dart';
import '../../models/settlement.dart';
import '../../models/user_profile.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import '../team/team_providers.dart';
import 'settlement_providers.dart';

String formatWon(int value) {
  final s = value.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '$buf원';
}

/// 정산 화면: 현재 동호회의 참여비 정산을 만들고 멤버별 납부를 관리한다.
class SettlementScreen extends ConsumerWidget {
  const SettlementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '정산'),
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

    final settlementsAsync = ref.watch(clubSettlementsProvider);
    final members = ref.watch(clubMembersProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: GradientAppBar(
        title: '정산',
        actions: [
          HeaderIconButton(
            icon: '➕',
            onPressed: () => _showCreateDialog(context, ref, club.id),
          ),
        ],
      ),
      body: settlementsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('정산을 불러오지 못했습니다.\n$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
        data: (settlements) {
          if (settlements.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('💰', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 12),
                    const Text('아직 정산이 없어요',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text('참여비 정산을 만들어 납부를 관리해보세요.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13, color: palette.textSecondary)),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: '정산 만들기',
                      expand: false,
                      onPressed: () =>
                          _showCreateDialog(context, ref, club.id),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final s in settlements)
                _SettlementCard(
                    settlement: s, clubId: club.id, members: members),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showCreateDialog(
      BuildContext context, WidgetRef ref, String clubId) async {
    final title = TextEditingController();
    final amount = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('정산 만들기'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              autofocus: true,
              decoration: const InputDecoration(
                  labelText: '제목', hintText: '예: 1/15 경기 참여비'),
            ),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: '1인당 금액(원)', hintText: '예: 5000'),
            ),
          ],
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
    );
    if (ok != true) return;
    final per = int.tryParse(amount.text.trim());
    if (title.text.trim().isEmpty || per == null || per < 0) return;
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;
    try {
      await ref.read(settlementRepositoryProvider).createSettlement(
            clubId: clubId,
            title: title.text,
            perPerson: per,
            createdBy: user.uid,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('정산 생성 실패: $e')));
      }
    }
  }
}

class _SettlementCard extends ConsumerWidget {
  const _SettlementCard({
    required this.settlement,
    required this.clubId,
    required this.members,
  });

  final Settlement settlement;
  final String clubId;
  final List<UserProfile> members;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final total = members.length;
    final goal = total * settlement.perPerson;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          title: Text(settlement.title,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '1인 ${formatWon(settlement.perPerson)} · '
              '납부 ${settlement.paidCount}/$total명 · '
              '${formatWon(settlement.collected)}'
              '${goal > 0 ? ' / ${formatWon(goal)}' : ''}',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ),
          childrenPadding: const EdgeInsets.only(bottom: 8),
          children: [
            if (members.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('멤버 정보를 불러오는 중...',
                    style: TextStyle(
                        fontSize: 13, color: palette.textSecondary)),
              )
            else
              ...members.map((m) {
                final paid = settlement.isPaid(m.uid);
                return CheckboxListTile(
                  value: paid,
                  activeColor: AppColors.success,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(m.name.isEmpty ? '이름 없음' : m.name,
                      style: const TextStyle(fontSize: 14)),
                  subtitle: Text(paid ? '납부 완료' : '미납',
                      style: TextStyle(
                          fontSize: 12,
                          color: paid
                              ? AppColors.success
                              : palette.textSecondary)),
                  onChanged: (v) => ref
                      .read(settlementRepositoryProvider)
                      .setPaid(
                        clubId: clubId,
                        settlementId: settlement.id,
                        uid: m.uid,
                        paid: v ?? false,
                      ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
