import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/util/payment_launcher.dart';
import '../../core/widgets/widgets.dart';
import '../../data/dues_repository.dart';
import '../../models/dues.dart';
import '../../models/fee.dart';
import '../../models/user_profile.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import '../team/team_providers.dart';
import 'dues_providers.dart';

/// 월 회비 화면: 달별 회비/계좌 설정 + 송금/대납 + 납부 현황.
class DuesScreen extends ConsumerStatefulWidget {
  const DuesScreen({super.key});

  @override
  ConsumerState<DuesScreen> createState() => _DuesScreenState();
}

class _DuesScreenState extends ConsumerState<DuesScreen> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '월 회비'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('동호회에 참여하면 월 회비를 관리할 수 있어요.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
      );
    }

    final month = monthKey(_month);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final isOwner = uid != null && uid == club.ownerUid;
    final members =
        ref.watch(clubMembersProvider).valueOrNull ?? const <UserProfile>[];
    final duesAsync = ref.watch(monthlyDuesProvider(month));
    final repo = ref.read(duesRepositoryProvider);

    return Scaffold(
      appBar: const GradientAppBar(title: '월 회비'),
      body: Column(
        children: [
          // 달 선택
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                    onPressed: () => _shift(-1),
                    icon: const Icon(Icons.chevron_left)),
                Text('${_month.year}년 ${_month.month}월',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                IconButton(
                    onPressed: () => _shift(1),
                    icon: const Icon(Icons.chevron_right)),
              ],
            ),
          ),
          Expanded(
            child: duesAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('불러오기 실패: $e')),
              data: (dues) {
                final paidCount = members
                    .where((m) => dues.payments[m.uid]?.paid == true)
                    .length;
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _DuesHeader(
                      dues: dues,
                      isOwner: isOwner,
                      onEdit: () =>
                          _showEditDialog(context, repo, club.id, dues),
                      onCopy: () => PaymentLauncher.copyAccount(context,
                          bank: dues.account.bank,
                          number: dues.account.number,
                          holder: dues.account.holder,
                          amount: dues.amount > 0 ? dues.amount : null),
                    ),
                    const SizedBox(height: 8),
                    Text('납부 $paidCount / ${members.length}명',
                        style: TextStyle(
                            fontSize: 13, color: palette.textSecondary)),
                    const SectionTitle('회원 납부 현황'),
                    for (final m in members)
                      _DuesTile(
                        name: m.name.isEmpty ? '이름 없음' : m.name,
                        amount: dues.amount,
                        payment: dues.payments[m.uid],
                        isMe: m.uid == uid,
                        canManage: isOwner || m.uid == uid,
                        onSend: dues.account.isNotEmpty && dues.amount > 0
                            ? () => PaymentLauncher.sendViaToss(context,
                                bank: dues.account.bank,
                                number: dues.account.number,
                                amount: dues.amount,
                                holder: dues.account.holder)
                            : null,
                        onMarkPaid: (byMe) => repo.setPayment(
                            club.id, month, m.uid,
                            paid: true,
                            paidByUid:
                                byMe && uid != m.uid ? uid : null),
                        onUndo: () => repo.setPayment(club.id, month, m.uid,
                            paid: false),
                        payerName: (id) {
                          for (final mm in members) {
                            if (mm.uid == id) return mm.name;
                          }
                          return '누군가';
                        },
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditDialog(BuildContext context, DuesRepository repo,
      String clubId, MonthlyDues dues) async {
    final amount = TextEditingController(
        text: dues.amount > 0 ? '${dues.amount}' : '');
    final bank = TextEditingController(text: dues.account.bank);
    final number = TextEditingController(text: dues.account.number);
    final holder = TextEditingController(text: dues.account.holder);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${dues.month} 회비 설정'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: '1인당 회비(원)')),
              TextField(
                  controller: bank,
                  decoration: const InputDecoration(
                      labelText: '은행', hintText: '예: 카카오뱅크')),
              TextField(
                  controller: number,
                  decoration: const InputDecoration(labelText: '계좌번호')),
              TextField(
                  controller: holder,
                  decoration: const InputDecoration(labelText: '예금주')),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('취소')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('저장')),
        ],
      ),
    );
    if (ok != true) return;
    await repo.setDues(
      clubId,
      dues.month,
      int.tryParse(amount.text.trim()) ?? 0,
      Account(
          bank: bank.text.trim(),
          number: number.text.trim(),
          holder: holder.text.trim()),
    );
  }
}

class _DuesHeader extends StatelessWidget {
  const _DuesHeader({
    required this.dues,
    required this.isOwner,
    required this.onEdit,
    required this.onCopy,
  });

  final MonthlyDues dues;
  final bool isOwner;
  final VoidCallback onEdit;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final acc = dues.account;
    return LeftAccentContainer(
      accent: AppColors.accent,
      background: palette.bgSecondary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                    dues.amount > 0
                        ? '이번 달 회비 ${wonFormat(dues.amount)}원'
                        : '회비 미설정',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              if (isOwner)
                TextButton(onPressed: onEdit, child: const Text('설정')),
            ],
          ),
          if (acc.isNotEmpty) ...[
            Text('${acc.bank} ${acc.number}'
                '${acc.holder.isNotEmpty ? ' (${acc.holder})' : ''}',
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: onCopy,
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('계좌 복사'),
            ),
          ],
        ],
      ),
    );
  }
}

class _DuesTile extends StatelessWidget {
  const _DuesTile({
    required this.name,
    required this.amount,
    required this.payment,
    required this.isMe,
    required this.canManage,
    required this.onSend,
    required this.onMarkPaid,
    required this.onUndo,
    required this.payerName,
  });

  final String name;
  final int amount;
  final Payment? payment;
  final bool isMe;
  final bool canManage;
  final VoidCallback? onSend;
  final void Function(bool byMe) onMarkPaid;
  final VoidCallback onUndo;
  final String Function(String) payerName;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final paid = payment?.paid == true;
    final byUid = payment?.paidByUid;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                        child: Text(name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600))),
                    if (isMe) ...[
                      const SizedBox(width: 6),
                      Text('(나)',
                          style: TextStyle(
                              fontSize: 11, color: palette.textSecondary)),
                    ],
                  ],
                ),
                if (paid)
                  Text(
                      byUid != null
                          ? '납부완료 · ${payerName(byUid)} 대납'
                          : '납부완료',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.success)),
              ],
            ),
          ),
          if (paid)
            Row(
              children: [
                const Icon(Icons.check_circle, color: AppColors.success),
                if (canManage)
                  IconButton(
                      icon: const Icon(Icons.undo, size: 18),
                      onPressed: onUndo),
              ],
            )
          else ...[
            if (onSend != null)
              FilledButton(
                onPressed: onSend,
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12)),
                child: Text(isMe ? '송금' : '대납'),
              ),
            const SizedBox(width: 6),
            OutlinedButton(
              onPressed: () => onMarkPaid(!isMe),
              style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10)),
              child: const Text('완료'),
            ),
          ],
        ],
      ),
    );
  }
}
