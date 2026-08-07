import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/user_repository.dart';
import '../../models/user_profile.dart';
import '../club/club_providers.dart';

/// 현재 동호회 멤버들의 프로필 목록. 동호회가 바뀌면 다시 조회한다.
final clubMembersProvider = FutureProvider<List<UserProfile>>((ref) async {
  final club = ref.watch(currentClubProvider);
  if (club == null) return const <UserProfile>[];
  return ref.watch(userRepositoryProvider).getProfiles(club.memberUids);
});

/// 팀 구성에서 방금 나눈 팀(팀색 -> 멤버 uid 목록). 경기 진행 화면에서
/// 경기 저장 시 함께 기록하는 데 사용한다. 아직 나누지 않았으면 null.
final currentTeamsProvider =
    StateProvider<Map<TeamColorToken, List<String>>?>((ref) => null);
