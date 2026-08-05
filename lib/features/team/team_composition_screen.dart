import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/mock/mock_data.dart';

/// 팀 구성 - 선호도 설정 (프로토타입 `team-composition-screen`) — 탭3 Teams.
class TeamCompositionScreen extends ConsumerStatefulWidget {
  const TeamCompositionScreen({super.key});

  @override
  ConsumerState<TeamCompositionScreen> createState() =>
      _TeamCompositionScreenState();
}

class _TeamCompositionScreenState
    extends ConsumerState<TeamCompositionScreen> {
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    // 프로토타입: 현재 사용자만 선택된 상태로 시작.
    _selected = {MockData.currentUser.id};
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final roster = ref.watch(rosterProvider);

    return Scaffold(
      appBar: const GradientAppBar(title: '팀 구성'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle('Step 1: 선호도 설정', topMargin: 0),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text('참여 인원을 선택해주세요',
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
          ),
          ...roster.map(
            (p) => PlayerCard(
              player: p,
              selected: _selected.contains(p.id),
              onToggle: () => setState(() => _selected.add(p.id)),
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: '다음 단계', onPressed: () => context.go('/rps')),
        ],
      ),
    );
  }
}
