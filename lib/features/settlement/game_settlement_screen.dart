import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/util/payment_launcher.dart';
import '../../core/widgets/widgets.dart';
import '../../data/club_repository.dart';
import '../../data/game_day_repository.dart';
import '../../models/fee.dart';
import '../../models/game_day.dart';
import '../../models/game_match.dart';
import '../../models/user_profile.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import '../team/team_providers.dart';
import '../gameday/game_day_providers.dart';

/// 세션 구장비 정산: 순위별 금액 + 딥링크 송금/대납 + 납부·미납 현황.
class GameSettlementScreen extends ConsumerWidget {
  const GameSettlementScreen({super.key, required this.gameDayId});

  final String gameDayId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);
    final gdAsync = ref.watch(gameDayProvider(gameDayId));
    final matches =
        ref.watch(gameMatchesProvider(gameDayId)).valueOrNull ??
            const <GameMatch>[];
    final members =
        ref.watch(clubMembersProvider).valueOrNull ?? const <UserProfile>[];
    final membersById = {for (final m in members) m.uid: m};
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    // 정산 금액·계좌 설정 권한: 회장 또는 지정 담당자.
    final canSettle = club != null && club.canSettle(uid);

    return Scaffold(
      appBar: const GradientAppBar(title: '구장비 정산'),
      body: gdAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('불러오기 실패: $e')),
        data: (gd) {
          if (gd == null || club == null) {
            return Center(
                child: Text('세션을 찾을 수 없어요.',
                    style: TextStyle(color: palette.textSecondary)));
          }
          final draft = gd.draft;
          if (draft == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('팀 편성을 마친 뒤 구장비를 정산할 수 있어요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.textSecondary)),
              ),
            );
          }

          String memberName(String u) =>
              membersById[u]?.name.isNotEmpty == true
                  ? membersById[u]!.name
                  : '알 수 없음';
          String refName(String r) => gd.nameOfRef(r, memberName);

          final colors = draft.colors.keys.toList();
          final standings = TeamStanding.fromMatches(colors, matches);
          final rankOfColor = {
            for (var i = 0; i < standings.length; i++) standings[i].color: i + 1
          };
          final fee = gd.fee ?? FeeSettings.empty;
          final repo = ref.read(gameDayRepositoryProvider);

          // 참가자(팀별): 주장 + 팀원.
          final rows = <_Row>[];
          for (final color in colors) {
            final rank = rankOfColor[color] ?? colors.length;
            final amount = fee.amountForRank(rank);
            final refs = <String>[
              draft.colors[color]!,
              ...(draft.teams[color] ?? const []),
            ];
            for (final r in refs) {
              rows.add(_Row(ref: r, color: color, rank: rank, amount: amount));
            }
          }
          final paidCount =
              rows.where((r) => gd.payments[r.ref]?.paid == true).length;
          final totalDue =
              rows.fold<int>(0, (sum, r) => sum + r.amount);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 계좌 + 순위별 금액
              _FeeCard(
                fee: fee,
                canManage: canSettle,
                onEdit: () => _showFeeDialog(
                    context, ref, repo, club.id, gd, colors.length, rows,
                    club.memberUids.toSet(), club.lastSettlementAccount),
                onCopy: () => PaymentLauncher.copyAccount(context,
                    bank: fee.account.bank,
                    number: fee.account.number,
                    holder: fee.account.holder),
              ),
              const SizedBox(height: 8),
              Text('납부 $paidCount / ${rows.length}명 · 예상 총액 ${wonFormat(totalDue)}원',
                  style: TextStyle(fontSize: 13, color: palette.textSecondary)),

              // 팀별 명단
              for (final color in colors) ...[
                SectionTitle(
                    '${_ko(color)} · ${rankOfColor[color] ?? '-'}위 · ${wonFormat(fee.amountForRank(rankOfColor[color] ?? colors.length))}원'),
                for (final row in rows.where((r) => r.color == color))
                  _PaymentTile(
                    name: refName(row.ref),
                    amount: row.amount,
                    payment: gd.payments[row.ref],
                    isMe: row.ref == uid,
                    canManage: canSettle || row.ref == uid,
                    account: fee.account,
                    canSend: fee.account.isNotEmpty && row.amount > 0,
                    onMarkPaid: (byMe) => repo.setPayment(club.id, gd.id, row.ref,
                        paid: true,
                        paidByUid: byMe && uid != row.ref ? uid : null),
                    onUndo: () => repo.setPayment(club.id, gd.id, row.ref,
                        paid: false),
                    payerName: (id) => refName(id),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _showFeeDialog(
      BuildContext context,
      WidgetRef ref,
      GameDayRepository repo,
      String clubId,
      GameDay gd,
      int teamCount,
      List<_Row> rows,
      Set<String> memberUids,
      Account? fallbackAccount) async {
    final fee = gd.fee ?? FeeSettings.empty;
    final amountCtrls = {
      for (var r = 1; r <= teamCount; r++)
        r: TextEditingController(
            text: fee.amountForRank(r) > 0 ? '${fee.amountForRank(r)}' : '')
    };
    // 이 세션 계좌가 있으면 그대로, 없으면 지난 정산에서 쓴 계좌를 기본값으로.
    // (금액은 항상 새로 입력 — 위 amountCtrls는 이 세션 값만 채운다)
    final acc = fee.account.isNotEmpty
        ? fee.account
        : (fallbackAccount ?? const Account());
    final bank = TextEditingController(text: acc.bank);
    final number = TextEditingController(text: acc.number);
    final holder = TextEditingController(text: acc.holder);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('구장비 · 계좌 설정'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var r = 1; r <= teamCount; r++)
                TextField(
                  controller: amountCtrls[r],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: '$r위 팀 1인당 금액(원)'),
                ),
              const SizedBox(height: 8),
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
    final amounts = <int, int>{};
    amountCtrls.forEach((rank, c) {
      final v = int.tryParse(c.text.trim());
      if (v != null && v > 0) amounts[rank] = v;
    });
    final newFee = FeeSettings(
      amounts: amounts,
      account: Account(
          bank: bank.text.trim(),
          number: number.text.trim(),
          holder: holder.text.trim()),
    );
    // 참석 회원별 납부 금액(용병 제외) — 정산 공지 푸시에 사용.
    final dues = <String, int>{};
    for (final r in rows) {
      if (!memberUids.contains(r.ref)) continue; // 용병은 알림 대상 아님
      final amount = newFee.amountForRank(r.rank);
      if (amount > 0) dues[r.ref] = amount;
    }
    await repo.publishSettlement(clubId, gd.id, newFee, dues);
    // 다음 정산에서 계좌를 자동 채우도록 동호회에 마지막 계좌를 저장(금액 제외).
    if (newFee.account.isNotEmpty) {
      await ref
          .read(clubRepositoryProvider)
          .setLastSettlementAccount(clubId, newFee.account);
    }
  }
}

class _Row {
  _Row(
      {required this.ref,
      required this.color,
      required this.rank,
      required this.amount});
  final String ref;
  final String color;
  final int rank;
  final int amount;
}

class _FeeCard extends StatelessWidget {
  const _FeeCard({
    required this.fee,
    required this.canManage,
    required this.onEdit,
    required this.onCopy,
  });

  final FeeSettings fee;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final acc = fee.account;
    return LeftAccentContainer(
      accent: AppColors.accent,
      background: palette.bgSecondary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('받는 계좌',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              if (canManage)
                TextButton(onPressed: onEdit, child: const Text('설정')),
            ],
          ),
          if (acc.isNotEmpty) ...[
            Text('${acc.bank} ${acc.number}'
                '${acc.holder.isNotEmpty ? ' (${acc.holder})' : ''}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: onCopy,
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('계좌 복사'),
            ),
          ] else
            Text(canManage ? '설정을 눌러 계좌와 순위별 금액을 입력하세요.' : '아직 계좌가 설정되지 않았어요.',
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
        ],
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({
    required this.name,
    required this.amount,
    required this.payment,
    required this.isMe,
    required this.canManage,
    required this.account,
    required this.canSend,
    required this.onMarkPaid,
    required this.onUndo,
    required this.payerName,
  });

  final String name;
  final int amount;
  final Payment? payment;
  final bool isMe;
  final bool canManage;
  final Account account;
  final bool canSend;
  final void Function(bool byMe) onMarkPaid;
  final VoidCallback onUndo;
  final String Function(String) payerName;

  /// 송금 방법 선택(토스/카카오페이/복사) 후, 권한이 있으면 완료 표시를 묻는다.
  Future<void> _handleSend(BuildContext context) async {
    final acted = await PaymentLauncher.showSendSheet(
      context,
      bank: account.bank,
      number: account.number,
      amount: amount,
      holder: account.holder,
    );
    if (!acted || !canManage) return; // 아무것도 안 골랐거나 완료 기록 권한 없으면 종료.
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('납부 완료 표시'),
        content: Text(isMe
            ? '송금을 진행했다면 내 몫을 납부 완료로 표시할까요?'
            : '대납을 진행했다면 이 사람을 납부 완료(대납)로 표시할까요?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('나중에')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('완료로 표시')),
        ],
      ),
    );
    if (ok == true) onMarkPaid(!isMe);
  }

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
                    Flexible(child: Text(name,
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                    if (isMe) ...[
                      const SizedBox(width: 6),
                      Text('(나)',
                          style: TextStyle(
                              fontSize: 11, color: palette.textSecondary)),
                    ],
                  ],
                ),
                Text('${wonFormat(amount)}원'
                    '${paid ? (byUid != null ? ' · ${payerName(byUid)} 대납' : ' · 납부완료') : ''}',
                    style: TextStyle(
                        fontSize: 12,
                        color: paid ? AppColors.success : palette.textSecondary)),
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
                    onPressed: onUndo,
                  ),
              ],
            )
          else ...[
            if (canSend)
              FilledButton(
                onPressed: () => _handleSend(context),
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12)),
                child: Text(isMe ? '송금' : '대납'),
              ),
            // 납부 기록(완료)은 회장·담당자 또는 본인만.
            if (canManage) ...[
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: () => onMarkPaid(!isMe),
                style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10)),
                child: const Text('완료'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

String _ko(String color) {
  switch (color) {
    case 'yellow':
      return '옐로';
    case 'blue':
      return '블루';
    case 'red':
      return '레드';
    default:
      return color;
  }
}
