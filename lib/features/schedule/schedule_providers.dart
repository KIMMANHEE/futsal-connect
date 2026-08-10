import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/schedule_repository.dart';
import '../../models/match_schedule.dart';
import '../club/club_providers.dart';

/// 현재 동호회의 경기 일정(일시 오름차순, 실시간). 동호회 없으면 빈 목록.
final clubSchedulesProvider = StreamProvider<List<MatchSchedule>>((ref) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <MatchSchedule>[]);
  return ref.watch(scheduleRepositoryProvider).watch(club.id);
});

/// 예정된 경기 목록(아직 지나지 않은 것만, 가까운 순).
final upcomingSchedulesProvider = Provider<List<MatchSchedule>>((ref) {
  final list =
      ref.watch(clubSchedulesProvider).valueOrNull ?? const <MatchSchedule>[];
  return list.where((s) => s.isUpcoming).toList();
});

/// 가장 가까운 예정 경기(대시보드 "다음 경기"용). 없으면 null.
final nextScheduleProvider = Provider<MatchSchedule?>((ref) {
  final upcoming = ref.watch(upcomingSchedulesProvider);
  return upcoming.isEmpty ? null : upcoming.first;
});
