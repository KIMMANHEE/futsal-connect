import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/chat_repository.dart';
import '../../data/user_repository.dart';
import '../../models/club_message.dart';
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
    final blocked = ref.watch(blockedUidsProvider).valueOrNull ?? const <String>{};
    final agreedTerms = ref.watch(chatTermsAgreedProvider).valueOrNull ?? false;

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
              data: (allMessages) {
                // 차단한 사용자의 메시지는 화면에서 숨긴다.
                final messages = allMessages
                    .where((m) => !blocked.contains(m.senderUid))
                    .toList();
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
                    final isMine = m.senderUid == uid;
                    final bubble = ChatBubble(
                      message: models.ChatMessage(
                        senderName: m.senderName,
                        senderInitials: m.initials,
                        text: m.text,
                        time: m.timeLabel,
                        isMine: isMine,
                      ),
                    );
                    // 남의 메시지는 길게 눌러 신고/차단할 수 있다.
                    if (isMine) return bubble;
                    return GestureDetector(
                      onLongPress: () => _showMessageActions(club.id, m),
                      child: bubble,
                    );
                  },
                );
              },
            ),
          ),
          // 최초 사용 전 커뮤니티 가이드라인 동의를 받는다. 동의 전에는
          // 메시지를 볼 수는 있으나 보낼 수 없다.
          if (!agreedTerms)
            _TermsGate(onAgree: _showTermsAndAgree)
          else
            _InputBar(
              controller: _input,
              sending: _sending,
              onSend: () => _send(club.id),
            ),
        ],
      ),
    );
  }

  /// 남의 메시지를 길게 눌렀을 때: 신고/차단 선택지를 보여준다.
  void _showMessageActions(String clubId, ClubMessage message) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('메시지 신고'),
                subtitle: Text('${message.senderName} 님의 부적절한 메시지를 신고합니다.'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _confirmReport(clubId, message);
                },
              ),
              ListTile(
                leading: const Icon(Icons.block, color: AppColors.error),
                title: const Text('사용자 차단',
                    style: TextStyle(color: AppColors.error)),
                subtitle: Text('${message.senderName} 님의 메시지를 더 이상 보지 않습니다.'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _confirmBlock(message);
                },
              ),
              ListTile(
                leading: const Icon(Icons.close),
                title: const Text('취소'),
                onTap: () => Navigator.of(sheetCtx).pop(),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmReport(String clubId, ClubMessage message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('메시지 신고'),
        content: const Text(
            '이 메시지를 부적절한 콘텐츠로 신고하시겠어요?\n'
            '접수된 신고는 24시간 이내에 검토되어 조치됩니다.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('취소')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('신고')),
        ],
      ),
    );
    if (ok != true) return;
    final me = ref.read(authStateProvider).valueOrNull;
    if (me == null) return;
    try {
      await ref.read(chatRepositoryProvider).reportMessage(
            clubId: clubId,
            message: message,
            reporterUid: me.uid,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('신고가 접수되었습니다. 24시간 이내에 검토됩니다.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('신고 실패: $e')));
      }
    }
  }

  Future<void> _confirmBlock(ClubMessage message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('사용자 차단'),
        content: Text('${message.senderName} 님을 차단하시겠어요?\n'
            '차단하면 이 사용자의 메시지가 더 이상 보이지 않습니다.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('취소')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('차단',
                  style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true) return;
    final me = ref.read(authStateProvider).valueOrNull;
    if (me == null) return;
    try {
      await ref
          .read(userRepositoryProvider)
          .blockUser(me.uid, message.senderUid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${message.senderName} 님을 차단했습니다.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('차단 실패: $e')));
      }
    }
  }

  /// 커뮤니티 가이드라인을 보여주고 동의를 받는다.
  Future<void> _showTermsAndAgree() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('커뮤니티 가이드라인'),
        content: const SingleChildScrollView(
          child: Text(
            'Futsal Connect 채팅을 이용하려면 아래에 동의해야 합니다.\n\n'
            '• 욕설, 괴롭힘, 차별, 성적·폭력적 표현 등 부적절한 콘텐츠를 '
            '게시하지 않습니다.\n'
            '• 부적절한 콘텐츠와 악의적 사용자에 대해 무관용 원칙이 적용됩니다.\n'
            '• 부적절한 메시지는 길게 눌러 신고할 수 있으며, 사용자를 차단할 수 '
            '있습니다.\n'
            '• 신고된 콘텐츠는 24시간 이내에 검토되어, 위반 콘텐츠 삭제 및 '
            '위반 사용자 이용 제한 등의 조치가 이루어집니다.',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('취소')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('동의합니다')),
        ],
      ),
    );
    if (ok != true) return;
    final me = ref.read(authStateProvider).valueOrNull;
    if (me == null) return;
    try {
      await ref.read(userRepositoryProvider).agreeChatTerms(me.uid);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('동의 처리 실패: $e')));
      }
    }
  }
}

/// 약관 동의 전 입력바 대신 표시되는 동의 유도 영역.
class _TermsGate extends StatelessWidget {
  const _TermsGate({required this.onAgree});

  final VoidCallback onAgree;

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '채팅을 이용하려면 커뮤니티 가이드라인에 동의해야 합니다.',
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: '가이드라인 보기 및 동의',
              onPressed: onAgree,
            ),
          ],
        ),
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
