import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/match_repository.dart';
import '../../models/match_record.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import '../team/team_providers.dart';
import 'scoring_providers.dart';

const _teamName = {
  TeamColorToken.blue: 'Blue',
  TeamColorToken.yellow: 'Yellow',
  TeamColorToken.red: 'Red',
};

/// 경기 진행 화면 (프로토타입 `scoring-screen`) — 탭4 Score.
///
/// 12분 타이머 + 3팀 스코어 증감. "경기 결과 저장"으로 현재 동호회에 기록한다.
class ScoringScreen extends ConsumerStatefulWidget {
  const ScoringScreen({super.key});

  @override
  ConsumerState<ScoringScreen> createState() => _ScoringScreenState();
}

class _ScoringScreenState extends ConsumerState<ScoringScreen> {
  static const _initialSeconds = 720; // 12:00
  int _seconds = _initialSeconds;
  bool _running = false;
  bool _saving = false;
  final Map<TeamColorToken, int> _scores = {
    TeamColorToken.blue: 0,
    TeamColorToken.yellow: 0,
    TeamColorToken.red: 0,
  };
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_running) return;
      setState(() {
        if (_seconds > 0) {
          _seconds--;
        } else {
          _running = false;
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _formatted {
    final m = _seconds ~/ 60;
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _bump(TeamColorToken team, int delta) {
    setState(() => _scores[team] = (_scores[team]! + delta).clamp(0, 99));
  }

  void _reset() {
    setState(() {
      _seconds = _initialSeconds;
      _running = false;
      for (final k in _scores.keys) {
        _scores[k] = 0;
      }
    });
  }

  Future<void> _save(String clubId) async {
    if (_saving) return;
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(matchRepositoryProvider).saveMatch(
            clubId: clubId,
            blue: _scores[TeamColorToken.blue]!,
            yellow: _scores[TeamColorToken.yellow]!,
            red: _scores[TeamColorToken.red]!,
            createdBy: user.uid,
            teams: ref.read(currentTeamsProvider),
          );
      // 저장한 팀 구성은 한 번 쓰고 비운다.
      ref.read(currentTeamsProvider.notifier).state = null;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('경기 결과를 저장했어요.')),
        );
        _reset();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('저장 실패: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);
    final matches = ref.watch(clubMatchesProvider).valueOrNull ?? const [];
    final teams = ref.watch(currentTeamsProvider);

    return Scaffold(
      appBar: const GradientAppBar(title: '경기 진행'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (teams != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.bgSecondary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '👥 팀 구성 반영됨 — '
                'Blue ${teams[TeamColorToken.blue]?.length ?? 0} · '
                'Yellow ${teams[TeamColorToken.yellow]?.length ?? 0} · '
                'Red ${teams[TeamColorToken.red]?.length ?? 0}명 '
                '(저장 시 개인 기록에 반영)',
                style: TextStyle(fontSize: 12, color: palette.textSecondary),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                Text(
                  _formatted,
                  style: const TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 8),
                Text(_running ? '⏱️ 진행 중' : '⏸️ 정지',
                    style:
                        TextStyle(fontSize: 14, color: palette.textSecondary)),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: _running ? '⏸️ 일시정지' : '▶️ 시작',
                  onPressed: () => setState(() => _running = !_running),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SecondaryButton(label: '↺ 리셋', onPressed: _reset),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final t in TeamColorToken.values) ...[
                if (t != TeamColorToken.blue) const SizedBox(width: 12),
                _ScoreTeam(
                  team: t,
                  name: _teamName[t]!,
                  score: _scores[t]!,
                  onBump: _bump,
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          if (club == null)
            Text('경기 결과를 저장하려면 먼저 동호회에 참여하세요.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.textSecondary))
          else
            PrimaryButton(
              label: _saving ? '저장 중...' : '경기 결과 저장',
              onPressed: _saving ? null : () => _save(club.id),
            ),
          if (matches.isNotEmpty) ...[
            const SectionTitle('최근 경기'),
            ...matches.take(5).map((m) => _MatchTile(match: m)),
          ],
        ],
      ),
    );
  }
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({required this.match});

  final MatchRecord match;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final w = match.winner;
    final result = w == null ? '무승부' : '${_teamName[w]} 승';
    final accent = w == null ? palette.textSecondary : AppColors.ofTeam(w);
    return LeftAccentContainer(
      accent: w == null ? palette.border : AppColors.ofTeam(w),
      background: palette.bgSecondary,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Blue ${match.blue} · Yellow ${match.yellow} · Red ${match.red}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('파랑 : 노랑 : 빨강 = ${match.scoreLine}',
                    style: TextStyle(
                        fontSize: 12, color: palette.textSecondary)),
              ],
            ),
          ),
          Text(result,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: accent)),
        ],
      ),
    );
  }
}

/// 팀별 스코어 증감 타일 (프로토타입 `.score-team`).
class _ScoreTeam extends StatelessWidget {
  const _ScoreTeam({
    required this.team,
    required this.name,
    required this.score,
    required this.onBump,
  });

  final TeamColorToken team;
  final String name;
  final int score;
  final void Function(TeamColorToken, int) onBump;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Expanded(
      child: LeftAccentContainer(
        accent: AppColors.ofTeam(team),
        background: palette.bgSecondary,
        padding: const EdgeInsets.all(12),
        margin: EdgeInsets.zero,
        child: Column(
          children: [
            Text(name,
                style: TextStyle(fontSize: 12, color: palette.textSecondary)),
            const SizedBox(height: 8),
            _miniButton(context, '− 제거', () => onBump(team, -1), false),
            Text('$score',
                style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary)),
            _miniButton(context, '+ 추가', () => onBump(team, 1), true),
          ],
        ),
      ),
    );
  }

  Widget _miniButton(
      BuildContext context, String label, VoidCallback onTap, bool primary) {
    final palette = Theme.of(context).palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primary ? AppColors.accent : palette.bgPrimary,
            borderRadius: BorderRadius.circular(8),
            border: primary ? null : Border.all(color: palette.border),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: primary ? Colors.white : palette.textPrimary)),
        ),
      ),
    );
  }
}
