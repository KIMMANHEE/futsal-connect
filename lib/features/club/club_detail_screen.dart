import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/club_repository.dart';
import '../../models/club.dart';
import '../../models/user_profile.dart';
import '../auth/auth_providers.dart';
import '../team/team_providers.dart';
import '../tier/tier_badge.dart';
import '../tier/tier_providers.dart';
import 'club_providers.dart';

/// 동호회 상세/회원 관리 화면: 현재 동호회의 멤버 명단, 초대코드, 나가기.
class ClubDetailScreen extends ConsumerWidget {
  const ClubDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '동호회'),
        body: Center(
          child: Text('선택된 동호회가 없습니다.',
              style: TextStyle(color: palette.textSecondary)),
        ),
      );
    }

    final membersAsync = ref.watch(clubMembersProvider);
    final myUid = ref.watch(authStateProvider).valueOrNull?.uid;

    return Scaffold(
      appBar: GradientAppBar(title: club.name),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _InviteCard(club: club),
          _QrInviteCard(code: club.inviteCode),
          SectionTitle('멤버 ${club.memberCount}명'),
          membersAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Text('멤버를 불러오지 못했습니다.\n$e',
                style: TextStyle(color: palette.textSecondary)),
            data: (members) => Column(
              children: [
                for (final m in members)
                  _MemberTile(
                    member: m,
                    isOwner: m.uid == club.ownerUid,
                    isMe: m.uid == myUid,
                    isSettlementManager: m.uid == club.settlementManagerUid,
                    isSessionManager:
                        club.sessionManagerUids.contains(m.uid),
                    canManage:
                        myUid == club.ownerUid && m.uid != club.ownerUid,
                    onToggleSettlement: () =>
                        _toggleSettlement(context, ref, club, m),
                    onToggleSession: () =>
                        _toggleSession(context, ref, club, m),
                  ),
              ],
            ),
          ),
          if (myUid == club.ownerUid)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '회원 오른쪽 ⋮ 메뉴에서 권한을 줄 수 있어요.\n'
                '· 정산 담당자: 경기 종료 알림을 받고 구장비 금액·계좌를 설정\n'
                '· 세션 권한: 경기 세션을 만들 수 있음',
                style: TextStyle(fontSize: 12, color: palette.textSecondary),
              ),
            ),
          const SizedBox(height: 16),
          SecondaryButton(
            label: '동호회 나가기',
            onPressed: () => _confirmLeave(context, ref, club, myUid),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLeave(
      BuildContext context, WidgetRef ref, Club club, String? myUid) async {
    if (myUid == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('동호회 나가기'),
        content: Text('"${club.name}" 동호회에서 나가시겠어요?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('취소')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('나가기')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(clubRepositoryProvider)
          .leaveClub(clubId: club.id, uid: myUid);
      ref.read(selectedClubIdProvider.notifier).state = null;
      if (context.mounted) context.pop();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('나가기 실패: $e')));
      }
    }
  }

  /// 정산 담당자 지정/해제(회장만).
  Future<void> _toggleSettlement(
      BuildContext context, WidgetRef ref, Club club, UserProfile m) async {
    final isNow = club.settlementManagerUid == m.uid;
    final name = m.name.isEmpty ? '이 회원' : m.name;
    try {
      await ref.read(clubRepositoryProvider).setSettlementManager(
            clubId: club.id,
            uid: isNow ? null : m.uid,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(isNow
                ? '$name 님을 정산 담당자에서 해제했어요.'
                : '$name 님을 정산 담당자로 지정했어요.')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('변경 실패: $e')));
      }
    }
  }

  /// 세션 생성 권한 부여/해제(회장만).
  Future<void> _toggleSession(
      BuildContext context, WidgetRef ref, Club club, UserProfile m) async {
    final isNow = club.sessionManagerUids.contains(m.uid);
    final name = m.name.isEmpty ? '이 회원' : m.name;
    try {
      await ref.read(clubRepositoryProvider).setSessionManager(
            clubId: club.id,
            uid: m.uid,
            grant: !isNow,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(isNow
                ? '$name 님의 세션 생성 권한을 해제했어요.'
                : '$name 님에게 세션 생성 권한을 부여했어요.')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('변경 실패: $e')));
      }
    }
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.club});

  final Club club;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('초대코드',
                    style:
                        TextStyle(fontSize: 12, color: palette.textSecondary)),
                const SizedBox(height: 4),
                SelectableText(
                  club.inviteCode,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: club.inviteCode));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('초대코드를 복사했어요.')),
              );
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('복사'),
          ),
        ],
      ),
    );
  }
}

/// 초대코드 QR. 캡처해 공유하거나 상대가 스캔해 가입할 수 있다.
/// QR은 스캔 가능성을 위해 항상 흰 배경/검은 모듈로 렌더한다.
class _QrInviteCard extends StatelessWidget {
  const _QrInviteCard({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return AppCard(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: QrImageView(
              data: code,
              version: QrVersions.auto,
              size: 160,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: Colors.black,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Colors.black,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('QR을 캡처해 공유하거나 상대가 스캔해 가입할 수 있어요',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: palette.textSecondary)),
        ],
      ),
    );
  }
}

class _MemberTile extends ConsumerWidget {
  const _MemberTile({
    required this.member,
    required this.isOwner,
    required this.isMe,
    this.isSettlementManager = false,
    this.isSessionManager = false,
    this.canManage = false,
    this.onToggleSettlement,
    this.onToggleSession,
  });

  final UserProfile member;
  final bool isOwner;
  final bool isMe;
  final bool isSettlementManager;
  final bool isSessionManager;
  final bool canManage;
  final VoidCallback? onToggleSettlement;
  final VoidCallback? onToggleSession;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final avg = ref.watch(averageTiersProvider)[member.uid];
    final initials = member.name.isEmpty
        ? '?'
        : (member.name.length >= 2
            ? member.name.substring(0, 2)
            : member.name);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          AppAvatar(label: initials, imageUrl: member.photoUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(member.name.isEmpty ? '이름 없음' : member.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 6),
                      _Badge(label: '나', color: AppColors.accent),
                    ],
                    if (isOwner) ...[
                      const SizedBox(width: 6),
                      _Badge(label: '회장', color: AppColors.warning),
                    ],
                    if (isSettlementManager) ...[
                      const SizedBox(width: 6),
                      _Badge(label: '정산', color: AppColors.success),
                    ],
                    if (isSessionManager) ...[
                      const SizedBox(width: 6),
                      _Badge(label: '세션', color: AppColors.accent),
                    ],
                  ],
                ),
                Row(
                  children: [
                    if (avg != null) ...[
                      TierBadge(level: avg.round()),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(member.metaLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: palette.textSecondary)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (canManage)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, size: 20),
              onSelected: (v) {
                if (v == 'settlement') onToggleSettlement?.call();
                if (v == 'session') onToggleSession?.call();
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'settlement',
                  child: Text(
                      isSettlementManager ? '정산 담당 해제' : '정산 담당 지정'),
                ),
                PopupMenuItem(
                  value: 'session',
                  child: Text(
                      isSessionManager ? '세션 권한 해제' : '세션 권한 부여'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label,
          style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700)),
    );
  }
}
