import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/theme/app_colors.dart';

/// Firestore `clubs/{clubId}/matches/{matchId}` 문서에 대응하는 경기 결과.
class MatchRecord {
  const MatchRecord({
    required this.id,
    required this.clubId,
    required this.blue,
    required this.yellow,
    required this.red,
    required this.createdBy,
    this.teams = const {},
    this.createdAt,
  });

  final String id;
  final String clubId;
  final int blue;
  final int yellow;
  final int red;
  final String createdBy;

  /// 팀별 참여 멤버 uid 목록(팀 구성에서 반영된 경우). 비어 있을 수 있음.
  final Map<TeamColorToken, List<String>> teams;
  final DateTime? createdAt;

  int scoreOf(TeamColorToken t) {
    switch (t) {
      case TeamColorToken.blue:
        return blue;
      case TeamColorToken.yellow:
        return yellow;
      case TeamColorToken.red:
        return red;
    }
  }

  /// 특정 사용자가 속한 팀(없으면 null).
  TeamColorToken? teamOf(String uid) {
    for (final entry in teams.entries) {
      if (entry.value.contains(uid)) return entry.key;
    }
    return null;
  }

  /// 사용자가 이 경기에 팀 멤버로 기록됐는지.
  bool includes(String uid) => teamOf(uid) != null;

  /// 최고 득점 팀. 단독 1위가 아니면(동점) null.
  TeamColorToken? get winner {
    final max = [blue, yellow, red].reduce((a, b) => a > b ? a : b);
    final leaders =
        TeamColorToken.values.where((t) => scoreOf(t) == max).toList();
    return leaders.length == 1 ? leaders.first : null;
  }

  /// "2 : 1 : 0" 형태의 스코어 표기(파랑:노랑:빨강).
  String get scoreLine => '$blue : $yellow : $red';

  factory MatchRecord.fromDoc(
      String clubId, String id, Map<String, dynamic> map) {
    final rawTeams = (map['teams'] as Map?) ?? const {};
    final teams = <TeamColorToken, List<String>>{};
    for (final t in TeamColorToken.values) {
      final list = (rawTeams[t.name] as List?)?.whereType<String>().toList();
      if (list != null && list.isNotEmpty) teams[t] = list;
    }
    return MatchRecord(
      id: id,
      clubId: clubId,
      blue: (map['blue'] as num?)?.toInt() ?? 0,
      yellow: (map['yellow'] as num?)?.toInt() ?? 0,
      red: (map['red'] as num?)?.toInt() ?? 0,
      createdBy: (map['createdBy'] as String?) ?? '',
      teams: teams,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
