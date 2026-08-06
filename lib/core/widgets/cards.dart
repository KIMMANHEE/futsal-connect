import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'buttons.dart';
import 'common.dart';

/// 인원 카드 (프로토타입 `.player-card`).
class PlayerCard extends StatelessWidget {
  const PlayerCard({
    super.key,
    required this.player,
    required this.selected,
    this.onToggle,
  });

  final Player player;
  final bool selected;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Opacity(
      opacity: selected ? 1 : 0.6,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.bgSecondary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            AppAvatar(label: player.initials),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: palette.textPrimary,
                    ),
                  ),
                  Text(
                    player.metaLine,
                    style: TextStyle(fontSize: 12, color: palette.textSecondary),
                  ),
                ],
              ),
            ),
            if (selected)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  '선택됨',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else
              SecondaryButton(label: '선택', expand: false, onPressed: onToggle),
          ],
        ),
      ),
    );
  }
}

/// 팀 결과 카드 (프로토타입 `.team-card`).
class TeamCard extends StatelessWidget {
  const TeamCard({
    super.key,
    required this.title,
    required this.scoreText,
    required this.members,
    required this.color,
  });

  final String title;
  final String scoreText;
  final List<String> members;
  final TeamColorToken color;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return AppCard(
      leftBorderColor: AppColors.ofTeam(color),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: palette.textPrimary)),
              Text(scoreText,
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary)),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 8),
          ...members.map(
            (m) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(m,
                  style:
                      TextStyle(fontSize: 12, color: palette.textSecondary)),
            ),
          ),
        ],
      ),
    );
  }
}

/// 통계 숫자 카드 (프로토타입 `.stat-card`).
class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent)),
          const SizedBox(height: 8),
          Text(label,
              style: TextStyle(fontSize: 13, color: palette.textSecondary)),
        ],
      ),
    );
  }
}

/// 채팅 말풍선 (프로토타입 `.chat-bubble`).
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final bubble = Container(
      constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.7),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: message.isMine ? AppColors.accent : palette.bgSecondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message.text,
        style: TextStyle(
          fontSize: 14,
          color: message.isMine ? Colors.white : palette.textPrimary,
        ),
      ),
    );

    final column = Column(
      crossAxisAlignment:
          message.isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        if (!message.isMine)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(message.senderName,
                style:
                    TextStyle(fontSize: 11, color: palette.textSecondary)),
          ),
        bubble,
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(message.time,
              style: TextStyle(fontSize: 11, color: palette.textSecondary)),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            message.isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!message.isMine) ...[
            AppAvatar(label: message.senderInitials, size: 28),
            const SizedBox(width: 8),
          ],
          Flexible(child: column),
        ],
      ),
    );
  }
}
