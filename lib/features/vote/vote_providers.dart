import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/vote_repository.dart';
import '../../models/match_vote.dart';
import '../club/club_providers.dart';

/// 현재 동호회의 투표 목록(최신순, 실시간).
/// 동호회가 없으면 빈 목록.
final clubVotesProvider = StreamProvider<List<MatchVote>>((ref) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <MatchVote>[]);
  return ref.watch(voteRepositoryProvider).watchVotes(club.id);
});

/// 현재 동호회의 가장 최근 투표(대시보드용). 없으면 null.
final latestVoteProvider = Provider<MatchVote?>((ref) {
  final votes = ref.watch(clubVotesProvider).valueOrNull ?? const <MatchVote>[];
  return votes.isEmpty ? null : votes.first;
});
