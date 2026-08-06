import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';

/// 라이브 스코어링 화면 (프로토타입 `scoring-screen`) — 탭4 Score.
///
/// 큰 타이머(초 단위 카운트다운, 12분=720초에서 시작), 3열 팀 스코어 증감.
class ScoringScreen extends StatefulWidget {
  const ScoringScreen({super.key});

  @override
  State<ScoringScreen> createState() => _ScoringScreenState();
}

class _ScoringScreenState extends State<ScoringScreen> {
  // 프로토타입 초기값: 11:47 = 707초, 스코어 3:1:2.
  int _seconds = 707;
  bool _running = true;
  final Map<TeamColorToken, int> _scores = {
    TeamColorToken.blue: 3,
    TeamColorToken.yellow: 1,
    TeamColorToken.red: 2,
  };
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_running) return;
      setState(() => _seconds = _seconds > 0 ? _seconds - 1 : 0);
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
    setState(() {
      final next = (_scores[team]! + delta).clamp(0, 99);
      _scores[team] = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Scaffold(
      appBar: const GradientAppBar(title: '경기 진행'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Text('게임 4 / 9',
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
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
                Text(_running ? '⏱️ 진행 중' : '⏸️ 일시정지',
                    style: TextStyle(
                        fontSize: 14, color: palette.textSecondary)),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: _running ? '⏸️ 일시정지' : '▶️ 재개',
                  onPressed: () => setState(() => _running = !_running),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(child: PrimaryButton(label: '➕ 골')),
              const SizedBox(width: 12),
              const Expanded(child: SecondaryButton(label: '🏁 종료')),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _ScoreTeam(
                  team: TeamColorToken.blue,
                  name: 'Blue',
                  score: _scores[TeamColorToken.blue]!,
                  onBump: _bump),
              const SizedBox(width: 12),
              _ScoreTeam(
                  team: TeamColorToken.yellow,
                  name: 'Yellow',
                  score: _scores[TeamColorToken.yellow]!,
                  onBump: _bump),
              const SizedBox(width: 12),
              _ScoreTeam(
                  team: TeamColorToken.red,
                  name: 'Red',
                  score: _scores[TeamColorToken.red]!,
                  onBump: _bump),
            ],
          ),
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
