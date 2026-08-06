import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/user_repository.dart';
import '../../models/user_profile.dart';
import '../club/club_providers.dart';

/// 현재 동호회 멤버들의 프로필 목록. 동호회가 바뀌면 다시 조회한다.
final clubMembersProvider = FutureProvider<List<UserProfile>>((ref) async {
  final club = ref.watch(currentClubProvider);
  if (club == null) return const <UserProfile>[];
  return ref.watch(userRepositoryProvider).getProfiles(club.memberUids);
});
