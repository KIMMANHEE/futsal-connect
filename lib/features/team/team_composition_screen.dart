import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../models/user_profile.dart';
import '../club/club_providers.dart';
import 'team_providers.dart';

const _teamColors = [
  TeamColorToken.blue,
  TeamColorToken.yellow,
  TeamColorToken.red,
];
const _teamNames = {
  TeamColorToken.blue: 'Blue',
  TeamColorToken.yellow: 'Yellow',
  TeamColorToken.red: 'Red',
};

/// 팀 구성 화면 (프로토타입 `team-composition-screen`) — 탭3 Teams.
/// 현재 동호회 멤버 중 참여자를 골라 3팀으로 무작위 배정한다.
class TeamCompositionScreen extends ConsumerStatefulWidget {
  const TeamCompositionScreen({super.key});

  @override
  ConsumerState<TeamCompositionScreen> createState() =>
      _TeamCompositionScreenState();
}

class _TeamCompositionScreenState
    extends ConsumerState<TeamCompositionScreen> {
  Set<String>? _selectedIds;
  List<List<UserProfile>>? _teams;

  void _shuffleTeams(List<UserProfile> members) {
    final selected = _selectedIds ?? const {};
    final pool = members.where((m) => selected.contains(m.uid)).toList()
      ..shuffle(Random());
    final teams = List.generate(3, (_) => <UserProfile>[]);
    for (var i = 0; i < pool.length; i++) {
      teams[i % 3].add(pool[i]);
    }
    setState(() => _teams = teams);
    // 경기 진행 화면에서 저장할 수 있도록 팀별 uid를 공유한다.
    ref.read(currentTeamsProvider.notifier).state = {
      for (var i = 0; i < _teamColors.length; i++)
        _teamColors[i]: teams[i].map((p) => p.uid).toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '팀 구성'),
        body: _NoClub(palette: palette),
      );
    }

    final membersAsync = ref.watch(clubMembersProvider);

    return Scaffold(
      appBar: const GradientAppBar(title: '팀 구성'),
      body: membersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('멤버를 불러오지 못했습니다.\n$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary)),
          ),
        ),
        data: (members) {
          _selectedIds ??= members.map((m) => m.uid).toSet();
          final selected = _selectedIds!;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SectionTitle('Step 1: 참여 인원 선택', topMargin: 0),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('참여할 멤버를 선택하세요 (${selected.length}명 선택됨)',
                    style: TextStyle(
                        fontSize: 13, color: palette.textSecondary)),
              ),
              ...members.map((m) => _MemberTile(
                    member: m,
                    selected: selected.contains(m.uid),
                    onToggle: () => setState(() {
                      if (selected.contains(m.uid)) {
                        selected.remove(m.uid);
                      } else {
                        selected.add(m.uid);
                      }
                    }),
                  )),
              const SizedBox(height: 16),
              PrimaryButton(
                label: _teams == null ? '팀 나누기' : '다시 섞기',
                onPressed: selected.length < 2
                    ? null
                    : () => _shuffleTeams(members),
              ),
              if (selected.length < 2)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('2명 이상 선택해야 팀을 나눌 수 있어요.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12, color: palette.textSecondary)),
                ),
              if (_teams != null) ...[
                const SectionTitle('팀 구성 결과'),
                for (var i = 0; i < _teams!.length; i++)
                  _TeamResultCard(
                    color: _teamColors[i],
                    name: _teamNames[_teamColors[i]]!,
                    members: _teams![i],
                  ),
                const SizedBox(height: 8),
                PrimaryButton(
                  label: '이 팀으로 경기 기록하기',
                  onPressed: () => context.go('/scoring'),
                ),
                const SizedBox(height: 8),
                SecondaryButton(
                  label: '가위바위보로 주장 순서 정하기',
                  onPressed: () => context.push('/rps'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.selected,
    required this.onToggle,
  });

  final UserProfile member;
  final bool selected;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final initials = member.name.isEmpty
        ? '?'
        : (member.name.length >= 2
            ? member.name.substring(0, 2)
            : member.name);
    return Opacity(
      opacity: selected ? 1 : 0.5,
      child: Container(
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
                  Text(member.name.isEmpty ? '이름 없음' : member.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14)),
                  Text(member.metaLine,
                      style: TextStyle(
                          fontSize: 12, color: palette.textSecondary)),
                ],
              ),
            ),
            Checkbox(
              value: selected,
              onChanged: (_) => onToggle(),
              activeColor: AppColors.accent,
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamResultCard extends StatelessWidget {
  const _TeamResultCard({
    required this.color,
    required this.name,
    required this.members,
  });

  final TeamColorToken color;
  final String name;
  final List<UserProfile> members;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return LeftAccentContainer(
      accent: AppColors.ofTeam(color),
      background: palette.bgSecondary,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('$name 팀',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.ofTeam(color))),
              const Spacer(),
              Text('${members.length}명',
                  style:
                      TextStyle(fontSize: 12, color: palette.textSecondary)),
            ],
          ),
          const SizedBox(height: 8),
          if (members.isEmpty)
            Text('인원 없음',
                style: TextStyle(fontSize: 13, color: palette.textSecondary))
          else
            ...members.map((m) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text('• ${m.name.isEmpty ? "이름 없음" : m.name}',
                      style: const TextStyle(fontSize: 14)),
                )),
        ],
      ),
    );
  }
}

class _NoClub extends StatelessWidget {
  const _NoClub({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🏟️', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            const Text('먼저 동호회에 참여하세요',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('팀 구성은 동호회 멤버로 진행됩니다.',
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            const SizedBox(height: 16),
            PrimaryButton(
              label: '동호회로 이동',
              expand: false,
              onPressed: () => context.push('/clubs'),
            ),
          ],
        ),
      ),
    );
  }
}
