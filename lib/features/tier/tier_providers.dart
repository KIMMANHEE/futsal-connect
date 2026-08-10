import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/rating_repository.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';

/// 내가 매긴 등급(targetUid -> level). 실시간.
final myRatingsProvider = StreamProvider<Map<String, int>>((ref) {
  final club = ref.watch(currentClubProvider);
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (club == null || uid == null) {
    return Stream.value(const <String, int>{});
  }
  return ref.watch(ratingRepositoryProvider).watchMine(club.id, uid);
});

/// 동호회 전체 평가 문서(scores 맵 목록). 평균 계산용.
final _allRatingsProvider = StreamProvider<List<Map<String, int>>>((ref) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <Map<String, int>>[]);
  return ref.watch(ratingRepositoryProvider).watchAll(club.id);
});

/// 일반 등급 = 회원(targetUid)별 평가 평균. 평가가 없으면 목록에서 제외.
final averageTiersProvider = Provider<Map<String, double>>((ref) {
  final all = ref.watch(_allRatingsProvider).valueOrNull ??
      const <Map<String, int>>[];
  final sum = <String, int>{};
  final count = <String, int>{};
  for (final scores in all) {
    scores.forEach((target, level) {
      sum[target] = (sum[target] ?? 0) + level;
      count[target] = (count[target] ?? 0) + 1;
    });
  }
  final avg = <String, double>{};
  for (final target in sum.keys) {
    final c = count[target]!;
    if (c > 0) avg[target] = sum[target]! / c;
  }
  return avg;
});
