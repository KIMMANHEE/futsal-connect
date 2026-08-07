import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/match_repository.dart';
import '../../models/match_record.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';

/// 현재 동호회의 경기 기록(최신순, 실시간). 동호회가 없으면 빈 목록.
final clubMatchesProvider = StreamProvider<List<MatchRecord>>((ref) {
  final club = ref.watch(currentClubProvider);
  if (club == null) return Stream.value(const <MatchRecord>[]);
  return ref.watch(matchRepositoryProvider).watchMatches(club.id);
});

/// 동호회 경기 기록에서 계산한 통계.
class ClubStats {
  const ClubStats({
    required this.totalMatches,
    required this.blueWins,
    required this.yellowWins,
    required this.redWins,
    required this.draws,
  });

  final int totalMatches;
  final int blueWins;
  final int yellowWins;
  final int redWins;
  final int draws;

  int winsOf(TeamColorToken t) {
    switch (t) {
      case TeamColorToken.blue:
        return blueWins;
      case TeamColorToken.yellow:
        return yellowWins;
      case TeamColorToken.red:
        return redWins;
    }
  }
}

/// 경기 기록을 집계한 동호회 통계.
final clubStatsProvider = Provider<ClubStats>((ref) {
  final matches =
      ref.watch(clubMatchesProvider).valueOrNull ?? const <MatchRecord>[];
  var blue = 0, yellow = 0, red = 0, draws = 0;
  for (final m in matches) {
    switch (m.winner) {
      case TeamColorToken.blue:
        blue++;
      case TeamColorToken.yellow:
        yellow++;
      case TeamColorToken.red:
        red++;
      case null:
        draws++;
    }
  }
  return ClubStats(
    totalMatches: matches.length,
    blueWins: blue,
    yellowWins: yellow,
    redWins: red,
    draws: draws,
  );
});

/// 로그인 사용자의 개인 경기 기록(팀 구성이 반영된 경기 기준).
class MyMatchStats {
  const MyMatchStats({required this.played, required this.wins});

  final int played;
  final int wins;

  int get winRate => played == 0 ? 0 : ((wins / played) * 100).round();
}

/// 내가 팀 멤버로 기록된 경기에서 참여수·승수·승률을 계산한다.
final myMatchStatsProvider = Provider<MyMatchStats>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  final matches =
      ref.watch(clubMatchesProvider).valueOrNull ?? const <MatchRecord>[];
  if (uid == null) return const MyMatchStats(played: 0, wins: 0);

  var played = 0, wins = 0;
  for (final m in matches) {
    final myTeam = m.teamOf(uid);
    if (myTeam == null) continue; // 팀 기록이 없는 경기는 제외
    played++;
    if (m.winner != null && m.winner == myTeam) wins++;
  }
  return MyMatchStats(played: played, wins: wins);
});
