import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/game_day_repository.dart';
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
  final AudioPlayer _player = AudioPlayer();

  @override
  void initState() {
    super.initState();
    // 무음(벨소리 Off) 모드에서도 호루라기 소리가 나도록 재생 카테고리를
    // playback으로 설정한다(iOS). best-effort — 실패해도 진동은 동작.
    try {
      AudioPlayer.global.setAudioContext(AudioContext(
        iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
        android: AudioContextAndroid(),
      ));
    } catch (_) {}
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _alarmTimer?.cancel();
    _player.dispose();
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
    // 호루라기 소리 1회 재생: 1분 전과 종료가 서로 다른 음원.
    _playWhistle(kind == 'end'
        ? 'sounds/whistle_end.mp3'
        : 'sounds/whistle_warn.mp3');
    // 진동은 알람을 끌 때까지 반복해 주의를 끈다.
    void buzz() => HapticFeedback.heavyImpact();
    buzz();
    _alarmTimer =
        Timer.periodic(const Duration(milliseconds: 800), (_) => buzz());
  }

  Future<void> _playWhistle(String asset) async {
    try {
      await _player.stop();
      await _player.play(AssetSource(asset));
    } catch (_) {
      // 재생 실패 시 진동만으로 대체(음원 누락·권한 등).
    }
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

          // 경기 종료·정산 시작은 주장 또는 회장만.
          final captainUids = gd.draft?.colors.values.toSet() ?? <String>{};
          final isCaptain = uid != null && captainUids.contains(uid);
          final canEnd = isOwner || isCaptain;
          // 경기 운영(새 경기 시작·스코어 변경·경기 종료·일시정지) 권한:
          // 회장 · 세션 권한자 · 주장.
          final canControl =
              isOwner || club.canManageSessions(uid) || isCaptain;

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
                    // 순위·승점표 (팀 × 매 경기 득점 매트릭스 + 승점)
                    const SectionTitle('순위 · 승점표', topMargin: 0),
                    if (finished.isEmpty)
                      Text('경기를 저장하면 승점표가 표시됩니다.',
                          style: TextStyle(color: palette.textSecondary))
                    else
                      _StandingsMatrix(
                        standings: standings,
                        finished: finished,
                        captainName: captainName,
                      ),

                    // 진행 중 경기
                    const SectionTitle('진행 중인 경기'),
                    if (liveMatch == null)
                      Text('진행 중인 경기가 없어요.',
                          style: TextStyle(color: palette.textSecondary))
                    else
                      _LiveMatchCard(
                        match: liveMatch,
                        captainName: captainName,
                        canControl: canControl,
                        onScore: (a, b) => repo.setScore(
                            club.id, gd.id, liveMatch.id,
                            scoreA: a, scoreB: b),
                        onPause: () {
                          _dismissAlarm();
                          repo.pause(club.id, gd.id, liveMatch.id,
                              DateTime.now().millisecondsSinceEpoch);
                        },
                        onResume: () {
                          final added = DateTime.now().millisecondsSinceEpoch -
                              liveMatch.pauseStartedAtMs;
                          repo.resume(club.id, gd.id, liveMatch.id,
                              added < 0 ? 0 : added);
                        },
                        onEnd: () {
                          _dismissAlarm();
                          repo.end(club.id, gd.id, liveMatch.id);
                        },
                      ),

                    // 새 경기 시작
                    if (canControl && gd.status != GameDayStatus.done) ...[
                      const SizedBox(height: 12),
                      PrimaryButton(
                        label: liveMatch != null ? '경기 종료 후 시작 가능' : '새 경기 시작',
                        onPressed: liveMatch != null
                            ? null
                            : () => _showStartDialog(
                                context, club.id, gd, colors, captainName),
                      ),
                    ],

                    // 모든 경기 종료 → 정산 시작 (주장 또는 회장)
                    if (gd.status == GameDayStatus.playing &&
                        liveMatch == null &&
                        finished.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      if (canEnd)
                        SecondaryButton(
                          label: '경기 종료 · 정산 시작',
                          onPressed: () => _confirmEnd(context, club.id, gd),
                        )
                      else
                        Text('모든 경기가 끝나면 주장 또는 회장이 정산을 시작합니다.',
                            style: TextStyle(
                                fontSize: 12, color: palette.textSecondary)),
                    ],

                    // 정산 단계: 구장비 정산 화면 진입.
                    if (gd.status == GameDayStatus.done) ...[
                      const SizedBox(height: 8),
                      PrimaryButton(
                        label: '구장비 정산 보기',
                        onPressed: () =>
                            context.push('/gameday/${gd.id}/settle'),
                      ),
                    ],

                    // 경기 결과: 팀별 총 승점 요약 후 경기 리스트.
                    if (finished.isNotEmpty) ...[
                      const SectionTitle('경기 결과'),
                      _PointsSummary(
                          standings: standings, captainName: captainName),
                      const SizedBox(height: 8),
                      for (var i = 0; i < finished.length; i++)
                        _MatchResultRow(
                          index: i + 1,
                          match: finished[i],
                          captainName: captainName,
                        ),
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

  /// 모든 경기 종료 → 세션을 정산 단계(done)로. 회장·담당자에게 알림이 간다.
  Future<void> _confirmEnd(
      BuildContext context, String clubId, GameDay gd) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('경기 종료 · 정산 시작'),
        content: const Text(
            '오늘 경기를 모두 종료하고 정산을 시작할까요?\n회장과 정산 담당자에게 알림이 전송됩니다.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('취소')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('종료')),
        ],
      ),
    );
    if (ok != true) return;
    await ref
        .read(gameDayRepositoryProvider)
        .updateStatus(clubId, gd.id, GameDayStatus.done);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('경기를 종료했어요. 정산 담당자에게 알림을 보냈습니다.')),
      );
    }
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

/// 팀 × 매 경기 득점 매트릭스 + 승점 표.
///
/// 행: 팀(승점 높은 순), 열: 1·2·3… 경기별 그 팀의 득점(미출전은 '–'),
/// 마지막 열: 승점(승 2·무 1·패 0). 경기 수가 많으면 가로 스크롤.
class _StandingsMatrix extends StatelessWidget {
  const _StandingsMatrix({
    required this.standings,
    required this.finished,
    required this.captainName,
  });

  final List<TeamStanding> standings;
  final List<GameMatch> finished;
  final String Function(String) captainName;

  static const _teamW = 116.0;
  static const _cellW = 30.0;
  static const _ptW = 44.0;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;

    Widget cell(String text,
        {double w = _cellW,
        Color? color,
        FontWeight weight = FontWeight.w500}) {
      return SizedBox(
        width: w,
        child: Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: color, fontWeight: weight)),
      );
    }

    final header = Row(
      children: [
        SizedBox(
          width: _teamW,
          child: Text('팀',
              style: TextStyle(fontSize: 12, color: palette.textSecondary)),
        ),
        for (var j = 0; j < finished.length; j++)
          cell('${j + 1}', color: palette.textSecondary),
        cell('승점', w: _ptW, color: palette.textSecondary),
      ],
    );

    List<Widget> teamRow(TeamStanding s) {
      final color = AppColors.ofTeam(_token(s.color));
      final cells = <Widget>[];
      for (final m in finished) {
        int? goals;
        var win = false;
        if (m.teamA == s.color) {
          goals = m.scoreA;
          win = m.scoreA > m.scoreB;
        } else if (m.teamB == s.color) {
          goals = m.scoreB;
          win = m.scoreB > m.scoreA;
        }
        cells.add(cell(
          goals?.toString() ?? '–',
          color: goals == null
              ? palette.textSecondary
              : (win ? color : palette.textPrimary),
          weight: win ? FontWeight.w800 : FontWeight.w500,
        ));
      }
      return [
        SizedBox(
          width: _teamW,
          child: Text('${_ko(s.color)}${captainName(s.color)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700, color: color)),
        ),
        ...cells,
        cell('${s.points}', w: _ptW, weight: FontWeight.w800),
      ];
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Divider(height: 1, color: palette.border),
            ),
            for (var i = 0; i < standings.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Row(children: teamRow(standings[i])),
            ],
          ],
        ),
      ),
    );
  }
}

class _LiveMatchCard extends StatelessWidget {
  const _LiveMatchCard({
    required this.match,
    required this.captainName,
    required this.canControl,
    required this.onScore,
    required this.onPause,
    required this.onResume,
    required this.onEnd,
  });

  final GameMatch match;
  final String Function(String) captainName;
  final bool canControl;
  final void Function(int scoreA, int scoreB) onScore;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final paused = match.isPaused;
    final rem = match.remainingSeconds(DateTime.now().millisecondsSinceEpoch);
    final over = rem <= 0;
    final mm = (rem.abs() ~/ 60).toString().padLeft(2, '0');
    final ss = (rem.abs() % 60).toString().padLeft(2, '0');
    final borderColor = paused
        ? AppColors.warning
        : (over ? AppColors.error : AppColors.accent);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 2),
      ),
      child: Column(
        children: [
          Text(over ? '+$mm:$ss (종료 시간 초과)' : '$mm:$ss',
              style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: borderColor)),
          if (paused)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text('⏸ 일시정지 중',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.warning)),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ScoreColumn(
                  color: _token(match.teamA),
                  label: '${_ko(match.teamA)}${captainName(match.teamA)}',
                  score: match.scoreA,
                  canControl: canControl,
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
                  canControl: canControl,
                  onInc: () => onScore(match.scoreA, match.scoreB + 1),
                  onDec: () => onScore(match.scoreA, match.scoreB - 1),
                ),
              ),
            ],
          ),
          if (canControl) ...[
            const SizedBox(height: 12),
            // 부상 등으로 잠시 멈출 때: 경기 종료 위에 일시정지/재개.
            SecondaryButton(
              label: paused ? '▶ 경기 재개' : '⏸ 일시 중지',
              onPressed: paused ? onResume : onPause,
            ),
            const SizedBox(height: 8),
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
    required this.canControl,
    required this.onInc,
    required this.onDec,
  });

  final TeamColorToken color;
  final String label;
  final int score;
  final bool canControl;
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
        if (canControl)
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

/// 팀별 총 승점 요약: "레드 8점 · 블루 6점 · 옐로 1점"(승점 높은 순).
class _PointsSummary extends StatelessWidget {
  const _PointsSummary({required this.standings, required this.captainName});

  final List<TeamStanding> standings;
  final String Function(String) captainName;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          for (final s in standings)
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: '${_ko(s.color)}${captainName(s.color)} ',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofTeam(_token(s.color)))),
              TextSpan(
                  text: '${s.points}점',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ])),
        ],
      ),
    );
  }
}

/// 종료된 한 경기의 결과 행: "N경기  레드 4 : 2 옐로   레드 승 +2".
class _MatchResultRow extends StatelessWidget {
  const _MatchResultRow({
    required this.index,
    required this.match,
    required this.captainName,
  });

  final int index;
  final GameMatch match;
  final String Function(String) captainName;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final ca = AppColors.ofTeam(_token(match.teamA));
    final cb = AppColors.ofTeam(_token(match.teamB));
    final a = match.scoreA;
    final b = match.scoreB;

    String result;
    Color resultColor;
    if (a > b) {
      result = '${_ko(match.teamA)} 승 +2';
      resultColor = ca;
    } else if (a < b) {
      result = '${_ko(match.teamB)} 승 +2';
      resultColor = cb;
    } else {
      result = '무승부 · 각 +1';
      resultColor = palette.textSecondary;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Text('$index경기',
                style: TextStyle(fontSize: 12, color: palette.textSecondary)),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '${_ko(match.teamA)} $a',
                    style: TextStyle(fontWeight: FontWeight.w700, color: ca)),
                const TextSpan(
                    text: '  :  ',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(
                    text: '$b ${_ko(match.teamB)}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: cb)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(result,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: resultColor)),
        ],
      ),
    );
  }
}
