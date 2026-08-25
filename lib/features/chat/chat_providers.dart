import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/chat_repository.dart';
import '../../data/user_repository.dart';
import '../../models/club_message.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';

/// 현재 동호회의 채팅 메시지(오래된→최신, 실시간).
/// 동호회가 없으면 빈 목록.
final clubMessagesProvider = StreamProvider<List<ClubMessage>>((ref) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <ClubMessage>[]);
  return ref.watch(chatRepositoryProvider).watchMessages(club.id);
});

/// 내가 차단한 사용자 uid 집합(실시간). 미로그인이면 빈 집합.
final blockedUidsProvider = StreamProvider<Set<String>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(const <String>{});
  return ref.watch(userRepositoryProvider).watchBlockedUids(user.uid);
});

/// 채팅 이용약관(커뮤니티 가이드라인) 동의 여부(실시간). 미로그인이면 false.
final chatTermsAgreedProvider = StreamProvider<bool>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(false);
  return ref.watch(userRepositoryProvider).watchChatTermsAgreed(user.uid);
});
