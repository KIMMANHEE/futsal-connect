import 'package:cloud_firestore/cloud_firestore.dart';

/// 경기 투표에 대한 응답 선택지.
enum VoteChoice {
  join('참여', '👍'),
  absent('불참', '👎'),
  undecided('미정', '🤷');

  const VoteChoice(this.label, this.emoji);
  final String label;
  final String emoji;
}

/// Firestore `clubs/{clubId}/votes/{voteId}` 문서에 대응하는 경기 투표 모델.
///
/// 각 멤버의 응답은 [responses] 맵(uid -> VoteChoice.name)에 저장하며,
/// 문서 하나를 실시간 구독해 집계한다.
class MatchVote {
  const MatchVote({
    required this.id,
    required this.clubId,
    required this.title,
    required this.matchInfo,
    required this.place,
    required this.createdBy,
    required this.responses,
    this.createdAt,
  });

  final String id;
  final String clubId;
  final String title;

  /// 경기 일시(자유 텍스트, 예: "1/15 수 19:00").
  final String matchInfo;
  final String place;
  final String createdBy;

  /// uid -> VoteChoice.name
  final Map<String, String> responses;
  final DateTime? createdAt;

  int countOf(VoteChoice choice) =>
      responses.values.where((v) => v == choice.name).length;

  /// 특정 사용자의 현재 선택(없으면 null).
  VoteChoice? choiceOf(String uid) {
    final v = responses[uid];
    if (v == null) return null;
    for (final c in VoteChoice.values) {
      if (c.name == v) return c;
    }
    return null;
  }

  factory MatchVote.fromDoc(String clubId, String id, Map<String, dynamic> map) {
    final raw = (map['responses'] as Map?) ?? const {};
    final responses = <String, String>{};
    raw.forEach((key, value) {
      if (key is String && value is String) responses[key] = value;
    });
    return MatchVote(
      id: id,
      clubId: clubId,
      title: (map['title'] as String?) ?? '',
      matchInfo: (map['matchInfo'] as String?) ?? '',
      place: (map['place'] as String?) ?? '',
      createdBy: (map['createdBy'] as String?) ?? '',
      responses: responses,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
