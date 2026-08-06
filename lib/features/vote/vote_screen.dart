import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/mock/mock_data.dart';
import '../../models/models.dart';

/// 투표 화면 (프로토타입 `vote-screen`) — 탭2 Vote.
class VoteScreen extends ConsumerWidget {
  const VoteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topics = ref.watch(voteTopicsProvider);
    return Scaffold(
      appBar: const GradientAppBar(title: '투표'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle('1/15 경기 투표', topMargin: 0),
          ...topics.map((t) => _TopicCard(topic: t)),
        ],
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.topic});

  final VoteTopic topic;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${topic.icon} ${topic.title}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          if (topic.subtitle != null) ...[
            const SizedBox(height: 8),
            Text(topic.subtitle!,
                style: TextStyle(fontSize: 14, color: palette.textSecondary)),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < topic.options.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _OptionButton(option: topic.options[i]),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.option});

  final VoteOption option;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final selected = option.selected;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : palette.bgPrimary,
          borderRadius: BorderRadius.circular(8),
          border: selected ? null : Border.all(color: palette.border),
        ),
        child: Text(
          '${option.label} (${option.count}명)',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : palette.textPrimary,
          ),
        ),
      ),
    );
  }
}
