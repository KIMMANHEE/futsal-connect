import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/rps_repository.dart';
import '../../models/rps_result.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import 'team_providers.dart';

const _teamNames = {
  TeamColorToken.blue: 'Blue',
  TeamColorToken.yellow: 'Yellow',
  TeamColorToken.red: 'Red',
};
const _hands = ['✊', '✌️', '✋']; // 바위/가위/보 (연출용)
const _medals = ['🥇', '🥈', '🥉'];

/// 가위바위보 주장 순서 미니게임.
///
/// 동호회에 속해 있으면 결과를 Firestore(`clubs/{clubId}/rps/current`)에 기록해
/// 같은 동호회원들의 화면이 **실시간으로 같은 결과**를 재생한다.
/// 동호회가 없으면 로컬 단독 모드로 동작한다.
class RpsScreen extends ConsumerStatefulWidget {
  const RpsScreen({super.key});

  @override
  ConsumerState<RpsScreen> createState() => _RpsScreenState();
}

class _RpsScreenState extends ConsumerState<RpsScreen> {
  final _rng = Random();
  Timer? _timer;
  int _countdown = 0;
  bool _running = false;

  int? _lastNonce; // 마지막으로 재생한 판(중복 재생 방지)
  RpsResult? _pending; // 카운트다운 후 공개할 결과
  RpsResult? _revealed; // 현재 화면에 표시 중인 결과

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  RpsResult _generate(String byName) {
    final order = [...TeamColorToken.values]..shuffle(_rng);
    final hands = {
      for (final t in TeamColorToken.values) t: _hands[_rng.nextInt(_hands.length)],
    };
    return RpsResult(
      order: order,
      hands: hands,
      drawnByName: byName,
      nonce: DateTime.now().millisecondsSinceEpoch,
    );
  }

  void _startCountdown(RpsResult result) {
    _timer?.cancel();
    setState(() {
      _pending = result;
      _running = true;
      _countdown = 3;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_countdown > 1) {
        setState(() => _countdown--);
      } else {
        t.cancel();
        setState(() {
          _running = false;
          _revealed = _pending;
        });
      }
    });
  }

  void _onDraw() {
    final club = ref.read(currentClubProvider);
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    final name =
        (profile?.name.isNotEmpty ?? false) ? profile!.name : '멤버';
    final result = _generate(name);
    if (club != null) {
      // Firestore에 기록 → 스트림 에코가 모든 기기(본인 포함)의 카운트다운을 촉발.
      ref.read(rpsRepositoryProvider).draw(club.id, result);
    } else {
      _startCountdown(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    // 동호회 모드: 새 판(nonce 변경)이 오면 카운트다운을 재생한다.
    // (동호회가 없으면 provider가 null을 내보내 콜백이 조기 반환된다.)
    ref.listen(currentRpsProvider, (prev, next) {
      final result = next.valueOrNull;
      if (result == null || result.nonce == 0) return;
      if (_lastNonce == null) {
        // 화면 진입 시 이미 있던 결과는 애니메이션 없이 바로 표시.
        _lastNonce = result.nonce;
        setState(() => _revealed = result);
      } else if (result.nonce != _lastNonce) {
        _lastNonce = result.nonce;
        _startCountdown(result);
      }
    });

    return Scaffold(
      appBar: const GradientAppBar(title: '가위바위보 주장 순서'),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Text(
              club != null
                  ? '같은 동호회원과 실시간으로 함께 순서를 정해요'
                  : '3팀의 주장 뽑기 순서를 가위바위보로 정해요',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
            const SizedBox(height: 24),
            Expanded(child: _body(palette)),
            PrimaryButton(
              label: _running
                  ? '두구두구...'
                  : (_revealed == null ? '가위바위보!' : '다시'),
              onPressed: _running ? null : _onDraw,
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
    final result = _revealed;
    if (result == null) {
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
        if (result.drawnByName.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('${result.drawnByName}님이 뽑았어요',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
          ),
        for (var i = 0; i < result.order.length; i++)
          _ResultRow(
            rank: i,
            team: result.order[i],
            hand: result.hands[result.order[i]] ?? '',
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
