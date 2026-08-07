import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/announcement_repository.dart';
import '../../models/announcement.dart';
import '../club/club_providers.dart';

/// 현재 동호회의 공지 목록(최신순, 실시간). 동호회 없으면 빈 목록.
final clubAnnouncementsProvider =
    StreamProvider<List<Announcement>>((ref) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <Announcement>[]);
  return ref.watch(announcementRepositoryProvider).watch(club.id);
});

/// 가장 최근 공지(대시보드용). 없으면 null.
final latestAnnouncementProvider = Provider<Announcement?>((ref) {
  final list =
      ref.watch(clubAnnouncementsProvider).valueOrNull ?? const <Announcement>[];
  return list.isEmpty ? null : list.first;
});
