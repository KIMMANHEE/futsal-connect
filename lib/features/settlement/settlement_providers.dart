import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settlement_repository.dart';
import '../../models/settlement.dart';
import '../club/club_providers.dart';

/// 현재 동호회의 정산 목록(최신순, 실시간). 동호회가 없으면 빈 목록.
final clubSettlementsProvider = StreamProvider<List<Settlement>>((ref) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <Settlement>[]);
  return ref.watch(settlementRepositoryProvider).watchSettlements(club.id);
});
