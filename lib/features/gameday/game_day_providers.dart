import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/game_day_repository.dart';
import '../../data/game_match_repository.dart';
import '../../models/game_day.dart';
import '../../models/game_match.dart';
import '../club/club_providers.dart';

/// 현재 동호회의 경기 세션 목록(최근순, 실시간).
final clubGameDaysProvider = StreamProvider<List<GameDay>>((ref) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <GameDay>[]);
  return ref.watch(gameDayRepositoryProvider).watch(club.id);
});

/// 특정 세션 실시간 구독(상세 화면용).
final gameDayProvider =
    StreamProvider.family<GameDay?, String>((ref, id) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(null);
  return ref.watch(gameDayRepositoryProvider).watchOne(club.id, id);
});

/// 특정 세션의 경기 목록(실시간).
final gameMatchesProvider =
    StreamProvider.family<List<GameMatch>, String>((ref, gdId) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <GameMatch>[]);
  return ref.watch(gameMatchRepositoryProvider).watch(club.id, gdId);
});

/// 가장 가까운 예정 세션(없으면 가장 최근). 대시보드용.
final currentGameDayProvider = Provider<GameDay?>((ref) {
  final list =
      ref.watch(clubGameDaysProvider).valueOrNull ?? const <GameDay>[];
  if (list.isEmpty) return null;
  final upcoming = list.where((g) => g.isUpcoming).toList();
  // list는 내림차순 → 예정 중 가장 가까운 건 upcoming의 마지막.
  if (upcoming.isNotEmpty) return upcoming.last;
  return list.first; // 최근 지난 세션
});
