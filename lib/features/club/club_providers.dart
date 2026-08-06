import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/club_repository.dart';
import '../../models/club.dart';
import '../auth/auth_providers.dart';

/// 내가 속한 동호회 목록(실시간).
final myClubsProvider = StreamProvider<List<Club>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(const <Club>[]);
  return ref.watch(clubRepositoryProvider).watchMyClubs(user.uid);
});

/// 현재 선택된 동호회 id. null이면 목록의 첫 번째를 현재 동호회로 본다.
final selectedClubIdProvider = StateProvider<String?>((ref) => null);

/// 현재 활성 동호회. 선택된 id가 있으면 그 동호회, 없으면 첫 번째.
/// 가입한 동호회가 없으면 null.
final currentClubProvider = Provider<Club?>((ref) {
  final clubs = ref.watch(myClubsProvider).valueOrNull ?? const <Club>[];
  if (clubs.isEmpty) return null;
  final selectedId = ref.watch(selectedClubIdProvider);
  if (selectedId != null) {
    for (final c in clubs) {
      if (c.id == selectedId) return c;
    }
  }
  return clubs.first;
});
