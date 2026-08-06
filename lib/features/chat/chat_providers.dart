import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/chat_repository.dart';
import '../../models/club_message.dart';
import '../club/club_providers.dart';

/// 현재 동호회의 채팅 메시지(오래된→최신, 실시간).
/// 동호회가 없으면 빈 목록.
final clubMessagesProvider = StreamProvider<List<ClubMessage>>((ref) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <ClubMessage>[]);
  return ref.watch(chatRepositoryProvider).watchMessages(club.id);
});
