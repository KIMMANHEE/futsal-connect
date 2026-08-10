import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/rating_repository.dart';
import '../../models/tier.dart';
import '../../models/user_profile.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import '../team/team_providers.dart';
import 'tier_badge.dart';
import 'tier_providers.dart';

enum _SortMode { name, tier }

/// 회원 등급 평가 화면.
///
/// 회원 각자가 다른 회원의 실력 등급(11단계)을 매기고, 전체 평균으로 산출한
/// "일반 등급"을 함께 본다.
class TierRatingScreen extends ConsumerStatefulWidget {
  const TierRatingScreen({super.key});

  @override
  ConsumerState<TierRatingScreen> createState() => _TierRatingScreenState();
}

class _TierRatingScreenState extends ConsumerState<TierRatingScreen> {
  _SortMode _sort = _SortMode.name;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '회원 등급'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('동호회에 참여하면 회원 등급을 평가할 수 있어요.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
      );
    }

    final myUid = ref.watch(authStateProvider).valueOrNull?.uid;
    final membersAsync = ref.watch(clubMembersProvider);
    final myRatings = ref.watch(myRatingsProvider).valueOrNull ??
        const <String, int>{};
    final avgTiers = ref.watch(averageTiersProvider);

    return Scaffold(
      appBar: GradientAppBar(
        title: '회원 등급',
        actions: [
          HeaderIconButton(
            icon: _sort == _SortMode.name ? '🔤' : '🏅',
            onPressed: () => setState(() => _sort =
                _sort == _SortMode.name ? _SortMode.tier : _SortMode.name),
          ),
        ],
      ),
      body: membersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('회원을 불러오지 못했습니다.\n$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
        data: (members) {
          final sorted = [...members];
          if (_sort == _SortMode.name) {
            sorted.sort((a, b) => a.name.compareTo(b.name));
          } else {
            sorted.sort((a, b) =>
                (avgTiers[b.uid] ?? 0).compareTo(avgTiers[a.uid] ?? 0));
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '회원 각자의 평가를 모아 평균 등급(일반 등급)을 계산합니다. '
                  '정렬: ${_sort == _SortMode.name ? "이름순" : "일반 등급순"}',
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
              ),
              for (final m in sorted)
                _MemberRatingTile(
                  member: m,
                  isMe: m.uid == myUid,
                  myScore: myRatings[m.uid],
                  average: avgTiers[m.uid],
                  onRate: (level) {
                    if (myUid == null) return;
                    ref
                        .read(ratingRepositoryProvider)
                        .setScore(club.id, myUid, m.uid, level);
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MemberRatingTile extends StatelessWidget {
  const _MemberRatingTile({
    required this.member,
    required this.isMe,
    required this.myScore,
    required this.average,
    required this.onRate,
  });

  final UserProfile member;
  final bool isMe;
  final int? myScore;
  final double? average;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final initials = member.name.isEmpty
        ? '?'
        : (member.name.length >= 2
            ? member.name.substring(0, 2)
            : member.name);
    final avgLabel = Tier.labelForAverage(average);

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
                      Text('(나)',
                          style: TextStyle(
                              fontSize: 12, color: palette.textSecondary)),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (average != null) ...[
                      TierBadge(level: average!.round()),
                      const SizedBox(width: 6),
                      Text('평균 ${average!.toStringAsFixed(1)}',
                          style: TextStyle(
                              fontSize: 11, color: palette.textSecondary)),
                    ] else
                      Text('아직 평가 없음',
                          style: TextStyle(
                              fontSize: 11, color: palette.textSecondary)),
                  ],
                ),
              ],
            ),
          ),
          if (!isMe)
            OutlinedButton(
              onPressed: () async {
                final picked = await _pickTier(context, myScore);
                if (picked != null) onRate(picked);
              },
              child: Text(myScore == null ? '평가' : Tier.label(myScore!),
                  style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  /// 11단계 등급을 고르는 바텀시트. 취소하면 null.
  Future<int?> _pickTier(BuildContext context, int? current) {
    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text('${member.name} 등급 선택',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            for (final level in Tier.levels.reversed)
              ListTile(
                leading: TierBadge(level: level),
                title: Text(Tier.label(level)),
                trailing: current == level
                    ? const Icon(Icons.check, color: Color(0xFF2196F3))
                    : null,
                onTap: () => Navigator.of(ctx).pop(level),
              ),
          ],
        ),
      ),
    );
  }
}
