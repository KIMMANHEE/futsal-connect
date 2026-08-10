import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/chat_repository.dart';
import '../../models/models.dart' as models;
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import 'chat_providers.dart';

/// 채팅 화면 (프로토타입 `chat-screen`) — 탭5 Chat.
/// 현재 동호회의 메시지를 실시간으로 표시하고 전송한다.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send(String clubId) async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    final name = (profile?.name.isNotEmpty ?? false)
        ? profile!.name
        : (user.displayName?.isNotEmpty ?? false)
            ? user.displayName!
            : '사용자';

    setState(() => _sending = true);
    _input.clear();
    try {
      await ref.read(chatRepositoryProvider).sendMessage(
            clubId: clubId,
            senderUid: user.uid,
            senderName: name,
            text: text,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('전송 실패: $e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);

    if (club == null) {
      return Scaffold(
        appBar: const GradientAppBar(title: '채팅'),
        body: _NoClub(palette: palette),
      );
    }

    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final messagesAsync = ref.watch(clubMessagesProvider);

    // 메시지가 바뀌면 맨 아래로 스크롤.
    ref.listen(clubMessagesProvider, (_, __) => _scrollToBottom());

    return Scaffold(
      appBar: GradientAppBar(title: club.name),
      body: Column(
        children: [
          Expanded(
            child: messagesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text('메시지를 불러오지 못했습니다.\n$e',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.textSecondary)),
              ),
              data: (messages) {
                if (messages.isEmpty) {
                  return Center(
                    child: Text('첫 메시지를 남겨보세요 👋',
                        style: TextStyle(color: palette.textSecondary)),
                  );
                }
                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final m = messages[i];
                    return ChatBubble(
                      message: models.ChatMessage(
                        senderName: m.senderName,
                        senderInitials: m.initials,
                        text: m.text,
                        time: m.timeLabel,
                        isMine: m.senderUid == uid,
                      ),
                    );
                  },
                );
              },
            ),
          ),
          _InputBar(
            controller: _input,
            sending: _sending,
            onSend: () => _send(club.id),
          ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: '메시지 입력...',
                  filled: true,
                  fillColor: palette.bgPrimary,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: palette.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: palette.border),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: sending ? null : onSend,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Text('➤',
                      style: TextStyle(color: Colors.white, fontSize: 16)),
                ),
              ),
            ),
          ],
        ),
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
            Text('채팅은 동호회 안에서 이루어집니다.',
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
