import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `clubs/{clubId}/gamedays/{gdId}/matches/{id}` — 세션 내 한 경기.
///
/// 두 팀(팀색)이 [durationMin]분 동안 겨루고, 실시간 스코어를 기록한다.
/// 종료 시 승점(승 2·무 1·패 0)을 순위 계산에 반영한다.
class GameMatch {
  const GameMatch({
    required this.id,
    required this.teamA,
    required this.teamB,
    required this.durationMin,
    required this.scoreA,
    required this.scoreB,
    required this.playing,
    required this.startedAtMs,
    this.endedAt,
  });

  final String id;

  /// 팀색 이름(yellow/blue/red).
  final String teamA;
  final String teamB;
  final int durationMin;
  final int scoreA;
  final int scoreB;

  /// 진행 중이면 true, 종료면 false.
  final bool playing;

  /// 시작 시각(밀리초 epoch) — 카운트다운 계산 기준.
  final int startedAtMs;
  final DateTime? endedAt;

  /// 남은 시간(초). 종료됐거나 시간이 지나면 0 이하.
  int remainingSeconds(int nowMs) {
    final elapsed = ((nowMs - startedAtMs) / 1000).floor();
    return durationMin * 60 - elapsed;
  }

  Map<String, dynamic> toMap() => {
        'teamA': teamA,
        'teamB': teamB,
        'durationMin': durationMin,
        'scoreA': scoreA,
        'scoreB': scoreB,
        'playing': playing,
        'startedAtMs': startedAtMs,
        if (endedAt != null) 'endedAt': Timestamp.fromDate(endedAt!),
      };

  factory GameMatch.fromDoc(String id, Map<String, dynamic> m) {
    return GameMatch(
      id: id,
      teamA: (m['teamA'] as String?) ?? '',
      teamB: (m['teamB'] as String?) ?? '',
      durationMin: (m['durationMin'] as num?)?.toInt() ?? 12,
      scoreA: (m['scoreA'] as num?)?.toInt() ?? 0,
      scoreB: (m['scoreB'] as num?)?.toInt() ?? 0,
      playing: (m['playing'] as bool?) ?? false,
      startedAtMs: (m['startedAtMs'] as num?)?.toInt() ?? 0,
      endedAt: (m['endedAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// 팀별 승점/전적 집계(순위 계산용).
class TeamStanding {
  TeamStanding(this.color);
  final String color;
  int wins = 0;
  int draws = 0;
  int losses = 0;
  int goalsFor = 0;
  int goalsAgainst = 0;

  int get points => wins * 2 + draws;
  int get played => wins + draws + losses;
  int get goalDiff => goalsFor - goalsAgainst;

  /// 종료된 경기 목록에서 팀색별 순위표를 계산한다.
  static List<TeamStanding> fromMatches(
      List<String> colors, List<GameMatch> matches) {
    final table = {for (final c in colors) c: TeamStanding(c)};
    for (final m in matches) {
      if (m.playing) continue; // 종료된 경기만 집계
      final a = table[m.teamA];
      final b = table[m.teamB];
      if (a == null || b == null) continue;
      a.goalsFor += m.scoreA;
      a.goalsAgainst += m.scoreB;
      b.goalsFor += m.scoreB;
      b.goalsAgainst += m.scoreA;
      if (m.scoreA > m.scoreB) {
        a.wins++;
        b.losses++;
      } else if (m.scoreA < m.scoreB) {
        b.wins++;
        a.losses++;
      } else {
        a.draws++;
        b.draws++;
      }
    }
    final list = table.values.toList();
    list.sort((x, y) {
      if (y.points != x.points) return y.points.compareTo(x.points);
      if (y.goalDiff != x.goalDiff) return y.goalDiff.compareTo(x.goalDiff);
      return y.goalsFor.compareTo(x.goalsFor);
    });
    return list;
  }
}
