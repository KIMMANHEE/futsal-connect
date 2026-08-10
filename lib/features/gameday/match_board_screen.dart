import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/game_match_repository.dart';
import '../../models/draft.dart';
import '../../models/game_day.dart';
import '../../models/game_match.dart';
import '../../models/user_profile.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import '../team/team_providers.dart';
import 'game_day_providers.dart';

/// 경기 진행 보드: 실시간 타이머·스코어·승점 순위.
///
/// 회장이 매 경기 두 팀·시간을 정해 시작하고, 실시간 스코어를 기록한다.
/// 종료 1분 전과 종료 시 알람이 울리며(진동+소리), "알람 끄기"로 멈춘다.
class MatchBoardScreen extends ConsumerStatefulWidget {
  const MatchBoardScreen({super.key, required this.gameDayId});

  final String gameDayId;

  @override
  ConsumerState<MatchBoardScreen> createState() => _MatchBoardScreenState();
}

class _MatchBoardScreenState extends ConsumerState<MatchBoardScreen> {
  Timer? _ticker;
  Timer? _alarmTimer;
  String? _alarm; // 'warn' | 'end' | null
  String? _warnMatchId; // 1분 전 알람을 이미 울린 경기
  String? _endMatchId; // 종료 알람을 이미 울린 경기

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _alarmTimer?.cancel();
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    setState(() {}); // 카운트다운 갱신
    final matches =
        ref.read(gameMatchesProvider(widget.gameDayId)).valueOrNull ??
            const <GameMatch>[];
    final live = matches.where((m) => m.playing).toList();
    if (live.isEmpty) return;
    final m = live.last;
    final rem = m.remainingSeconds(DateTime.now().millisecondsSinceEpoch);
    if (rem <= 0) {
      if (_endMatchId != m.id) {
        _endMatchId = m.id;
        _fireAlarm('end');
      }
    } else if (rem <= 60) {
      if (_warnMatchId != m.id) {
        _warnMatchId = m.id;
        _fireAlarm('warn');
      }
    }
  }

  void _fireAlarm(String kind) {
    _alarmTimer?.cancel();
    setState(() => _alarm = kind);
    void buzz() {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    }

    buzz();
    _alarmTimer =
        Timer.periodic(const Duration(milliseconds: 800), (_) => buzz());
  }

  void _dismissAlarm() {
    _alarmTimer?.cancel();
    setState(() => _alarm = null);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);
    final gdAsync = ref.watch(gameDayProvider(widget.gameDayId));
    final matches =
        ref.watch(gameMatchesProvider(widget.gameDayId)).valueOrNull ??
            const <GameMatch>[];
    final members =
        ref.watch(clubMembersProvider).valueOrNull ?? const <UserProfile>[];
    final membersById = {for (final m in members) m.uid: m};
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final isOwner = club != null && uid != null && uid == club.ownerUid;

    return Scaffold(
      appBar: const GradientAppBar(title: '경기 진행 · 순위'),
      body: gdAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('불러오기 실패: $e')),
        data: (gd) {
          if (gd == null || club == null) {
            return Center(
                child: Text('세션을 찾을 수 없어요.',
                    style: TextStyle(color: palette.textSecondary)));
          }

          final colors = _teamColors(gd);
          String captainName(String color) {
            final capUid = gd.draft?.colors[color];
            if (capUid == null) return '';
            final n = membersById[capUid]?.name ?? '';
            return n.isEmpty ? '' : ' ($n)';
          }

          final standings = TeamStanding.fromMatches(colors, matches);
          final live = matches.where((m) => m.playing).toList();
          final liveMatch = live.isEmpty ? null : live.last;
          final finished = matches.where((m) => !m.playing).toList();

          final repo = ref.read(gameMatchRepositoryProvider);

          return Column(
            children: [
              if (_alarm != null)
                _AlarmBanner(
                  kind: _alarm!,
                  onDismiss: _dismissAlarm,
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // 순위표
                    const SectionTitle('순위 (승점)', topMargin: 0),
                    _StandingsTable(
                        standings: standings, captainName: captainName),

                    // 진행 중 경기
                    const SectionTitle('진행 중인 경기'),
                    if (liveMatch == null)
                      Text('진행 중인 경기가 없어요.',
                          style: TextStyle(color: palette.textSecondary))
                    else
                      _LiveMatchCard(
                        match: liveMatch,
                        captainName: captainName,
                        isOwner: isOwner,
                        onScore: (a, b) => repo.setScore(
                            club.id, gd.id, liveMatch.id,
                            scoreA: a, scoreB: b),
                        onEnd: () {
                          _dismissAlarm();
                          repo.end(club.id, gd.id, liveMatch.id);
                        },
                      ),

                    // 새 경기 시작
                    if (isOwner) ...[
                      const SizedBox(height: 12),
                      PrimaryButton(
                        label: liveMatch != null ? '경기 종료 후 시작 가능' : '새 경기 시작',
                        onPressed: liveMatch != null
                            ? null
                            : () => _showStartDialog(
                                context, club.id, gd, colors, captainName),
                      ),
                    ],

                    // 종료된 경기
                    if (finished.isNotEmpty) ...[
                      const SectionTitle('종료된 경기'),
                      for (final m in finished.reversed)
                        _FinishedMatchRow(
                            match: m, captainName: captainName),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<String> _teamColors(GameDay gd) {
    final fromDraft = gd.draft?.colors.keys.toList();
    if (fromDraft != null && fromDraft.isNotEmpty) return fromDraft;
    final count = gd.teamCount ?? 2;
    return draftColorOrder.take(count).map((t) => t.name).toList();
  }

  Future<void> _showStartDialog(BuildContext context, String clubId,
      GameDay gd, List<String> colors, String Function(String) captainName) async {
    String teamA = colors.isNotEmpty ? colors.first : 'yellow';
    String teamB = colors.length > 1 ? colors[1] : 'blue';
    int minutes = 12;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('새 경기 시작'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('팀 A'),
              Wrap(
                spacing: 8,
                children: [
                  for (final c in colors)
                    ChoiceChip(
                      label: Text('${_ko(c)}${captainName(c)}'),
                      selected: teamA == c,
                      onSelected: (_) => setLocal(() {
                        teamA = c;
                        if (teamB == c) {
                          teamB = colors.firstWhere((x) => x != c,
                              orElse: () => c);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('팀 B'),
              Wrap(
                spacing: 8,
                children: [
                  for (final c in colors.where((x) => x != teamA))
                    ChoiceChip(
                      label: Text('${_ko(c)}${captainName(c)}'),
                      selected: teamB == c,
                      onSelected: (_) => setLocal(() => teamB = c),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('진행 시간'),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () =>
                        setLocal(() => minutes = (minutes - 1).clamp(1, 90)),
                  ),
                  Text('$minutes분',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () =>
                        setLocal(() => minutes = (minutes + 1).clamp(1, 90)),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('취소')),
            FilledButton(
                onPressed: teamA == teamB
                    ? null
                    : () => Navigator.of(ctx).pop(true),
                child: const Text('시작')),
          ],
        ),
      ),
    );
    if (ok != true || teamA == teamB) return;
    await ref.read(gameMatchRepositoryProvider).start(
          clubId: clubId,
          gdId: gd.id,
          teamA: teamA,
          teamB: teamB,
          durationMin: minutes,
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

TeamColorToken _token(String color) => TeamColorToken.values
    .firstWhere((t) => t.name == color, orElse: () => TeamColorToken.blue);

class _AlarmBanner extends StatelessWidget {
  const _AlarmBanner({required this.kind, required this.onDismiss});

  final String kind;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isEnd = kind == 'end';
    final color = isEnd ? AppColors.error : AppColors.warning;
    return Material(
      color: color,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.alarm, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(isEnd ? '⏱️ 경기 종료!' : '⏱️ 종료 1분 전!',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16)),
              ),
              TextButton(
                onPressed: onDismiss,
                style: TextButton.styleFrom(
                    backgroundColor: Colors.white),
                child: Text('알람 끄기',
                    style: TextStyle(
                        color: color, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StandingsTable extends StatelessWidget {
  const _StandingsTable(
      {required this.standings, required this.captainName});

  final List<TeamStanding> standings;
  final String Function(String) captainName;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Column(
      children: [
        for (var i = 0; i < standings.length; i++)
          _standingRow(context, i, standings[i], palette),
      ],
    );
  }

  Widget _standingRow(
      BuildContext context, int rank, TeamStanding s, AppPalette palette) {
    final color = AppColors.ofTeam(_token(s.color));
    const medals = ['🥇', '🥈', '🥉'];
    return LeftAccentContainer(
      accent: color,
      background: palette.bgSecondary,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Text(rank < medals.length ? medals[rank] : '${rank + 1}',
              style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_ko(s.color)}${captainName(s.color)}',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: color)),
                Text('${s.wins}승 ${s.draws}무 ${s.losses}패 · 득실 ${s.goalDiff >= 0 ? '+' : ''}${s.goalDiff}',
                    style: TextStyle(
                        fontSize: 12, color: palette.textSecondary)),
              ],
            ),
          ),
          Text('${s.points}점',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 16)),
        ],
      ),
    );
  }
}

class _LiveMatchCard extends StatelessWidget {
  const _LiveMatchCard({
    required this.match,
    required this.captainName,
    required this.isOwner,
    required this.onScore,
    required this.onEnd,
  });

  final GameMatch match;
  final String Function(String) captainName;
  final bool isOwner;
  final void Function(int scoreA, int scoreB) onScore;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final rem = match.remainingSeconds(DateTime.now().millisecondsSinceEpoch);
    final over = rem <= 0;
    final mm = (rem.abs() ~/ 60).toString().padLeft(2, '0');
    final ss = (rem.abs() % 60).toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: over ? AppColors.error : AppColors.accent, width: 2),
      ),
      child: Column(
        children: [
          Text(over ? '+$mm:$ss (종료 시간 초과)' : '$mm:$ss',
              style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: over ? AppColors.error : AppColors.accent)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ScoreColumn(
                  color: _token(match.teamA),
                  label: '${_ko(match.teamA)}${captainName(match.teamA)}',
                  score: match.scoreA,
                  isOwner: isOwner,
                  onInc: () => onScore(match.scoreA + 1, match.scoreB),
                  onDec: () => onScore(match.scoreA - 1, match.scoreB),
                ),
              ),
              const Text('vs',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 16)),
              Expanded(
                child: _ScoreColumn(
                  color: _token(match.teamB),
                  label: '${_ko(match.teamB)}${captainName(match.teamB)}',
                  score: match.scoreB,
                  isOwner: isOwner,
                  onInc: () => onScore(match.scoreA, match.scoreB + 1),
                  onDec: () => onScore(match.scoreA, match.scoreB - 1),
                ),
              ),
            ],
          ),
          if (isOwner) ...[
            const SizedBox(height: 12),
            PrimaryButton(label: '경기 종료', onPressed: onEnd),
          ],
        ],
      ),
    );
  }
}

class _ScoreColumn extends StatelessWidget {
  const _ScoreColumn({
    required this.color,
    required this.label,
    required this.score,
    required this.isOwner,
    required this.onInc,
    required this.onDec,
  });

  final TeamColorToken color;
  final String label;
  final int score;
  final bool isOwner;
  final VoidCallback onInc;
  final VoidCallback onDec;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.ofTeam(color);
    return Column(
      children: [
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w700, color: c)),
        Text('$score',
            style: TextStyle(
                fontSize: 44, fontWeight: FontWeight.w800, color: c)),
        if (isOwner)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                  onPressed: onDec,
                  icon: const Icon(Icons.remove_circle_outline)),
              IconButton(
                  onPressed: onInc,
                  icon: const Icon(Icons.add_circle, size: 30)),
            ],
          ),
      ],
    );
  }
}

class _FinishedMatchRow extends StatelessWidget {
  const _FinishedMatchRow(
      {required this.match, required this.captainName});

  final GameMatch match;
  final String Function(String) captainName;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${_ko(match.teamA)} ${match.scoreA} : ${match.scoreB} ${_ko(match.teamB)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Text('${match.durationMin}분',
              style: TextStyle(fontSize: 12, color: palette.textSecondary)),
        ],
      ),
    );
  }
}
