import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/dues_repository.dart';
import '../../models/dues.dart';
import '../club/club_providers.dart';

/// 특정 달('yyyy-MM')의 월 회비 실시간 구독.
final monthlyDuesProvider =
    StreamProvider.family<MonthlyDues, String>((ref, month) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(MonthlyDues.empty(month));
  return ref.watch(duesRepositoryProvider).watch(club.id, month);
});
