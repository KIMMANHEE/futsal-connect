import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';

const _teamNames = {
  TeamColorToken.blue: 'Blue',
  TeamColorToken.yellow: 'Yellow',
  TeamColorToken.red: 'Red',
};
const _hands = ['✊', '✌️', '✋']; // 바위/가위/보 (연출용)
const _medals = ['🥇', '🥈', '🥉'];

/// 가위바위보 주장 순서 미니게임 (로컬).
///
/// 3팀(파랑/노랑/빨강)의 주장 뽑기 순서를 정한다. "가위바위보!"를 누르면
/// 카운트다운 후 무작위 순서가 정해지고 1/2/3등으로 표시된다.
class RpsScreen extends StatefulWidget {
  const RpsScreen({super.key});

  @override
  State<RpsScreen> createState() => _RpsScreenState();
}

class _RpsScreenState extends State<RpsScreen> {
  final _rng = Random();
  Timer? _timer;
  int _countdown = 0;
  bool _running = false;
  List<TeamColorToken>? _order; // 1등 → 3등
  Map<TeamColorToken, String> _handOf = {};

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    setState(() {
      _order = null;
      _running = true;
      _countdown = 3;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_countdown > 1) {
        setState(() => _countdown--);
      } else {
        t.cancel();
        _reveal();
      }
    });
  }

  void _reveal() {
    final order = [...TeamColorToken.values]..shuffle(_rng);
    final hands = {
      for (final team in TeamColorToken.values)
        team: _hands[_rng.nextInt(_hands.length)],
    };
    setState(() {
      _running = false;
      _order = order;
      _handOf = hands;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Scaffold(
      appBar: const GradientAppBar(title: '가위바위보 주장 순서'),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Text('3팀의 주장 뽑기 순서를 가위바위보로 정해요',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            const SizedBox(height: 24),
            Expanded(child: _body(palette)),
            PrimaryButton(
              label: _running
                  ? '두구두구...'
                  : (_order == null ? '가위바위보!' : '다시'),
              onPressed: _running ? null : _start,
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(AppPalette palette) {
    if (_running) {
      return Center(
        child: Text('$_countdown',
            style: const TextStyle(
                fontSize: 96,
                fontWeight: FontWeight.w800,
                color: AppColors.accent)),
      );
    }
    if (_order == null) {
      // 대기 상태: 3팀을 나란히
      return Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final t in TeamColorToken.values) ...[
              if (t != TeamColorToken.blue) const SizedBox(width: 12),
              _TeamChip(team: t),
            ],
          ],
        ),
      );
    }
    // 결과: 1등 → 3등
    return ListView(
      children: [
        for (var i = 0; i < _order!.length; i++)
          _ResultRow(
            rank: i,
            team: _order![i],
            hand: _handOf[_order![i]] ?? '',
          ),
      ],
    );
  }
}

class _TeamChip extends StatelessWidget {
  const _TeamChip({required this.team});

  final TeamColorToken team;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.ofTeam(team);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(height: 8),
        Text(_teamNames[team]!,
            style: TextStyle(fontWeight: FontWeight.w600, color: color)),
      ],
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.rank,
    required this.team,
    required this.hand,
  });

  final int rank;
  final TeamColorToken team;
  final String hand;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final color = AppColors.ofTeam(team);
    return LeftAccentContainer(
      accent: color,
      background: palette.bgSecondary,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Text(_medals[rank], style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 12),
          Expanded(
            child: Text('${rank + 1}순위 · ${_teamNames[team]} 팀',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700, color: color)),
          ),
          Text(hand, style: const TextStyle(fontSize: 28)),
        ],
      ),
    );
  }
}
