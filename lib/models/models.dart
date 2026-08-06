import '../core/theme/app_colors.dart';

/// 1단계 목업 데이터용 순수 Dart 모델 모음.
///
/// Firestore 연동(2단계 이후) 전, 화면을 채우기 위한 최소 모델이다.
/// 직렬화(fromJson/toJson)는 Firestore 연동 시점에 추가한다.

/// 주발.
enum Foot {
  right('오른발'),
  left('왼발'),
  both('양발');

  const Foot(this.label);
  final String label;
}

/// 포지션.
enum Position {
  defender('수비'),
  midfielder('미드필더'),
  forward('공격');

  const Position(this.label);
  final String label;
}

/// 회원(인원).
class Player {
  const Player({
    required this.id,
    required this.name,
    required this.initials,
    required this.position,
    required this.foot,
    required this.heightCm,
    this.weightKg,
    this.ageYears,
  });

  final String id;
  final String name;
  final String initials;
  final Position position;
  final Foot foot;
  final int heightCm;
  final int? weightKg;
  final int? ageYears;

  /// "수비 • 오른발 • 178cm" 형태의 메타 문자열.
  String get metaLine => '${position.label} • ${foot.label} • ${heightCm}cm';
}

/// 팀(파랑/노랑/빨강) + 스코어.
class MatchTeam {
  const MatchTeam({
    required this.color,
    this.captain,
    this.members = const [],
    this.score = 0,
  });

  final TeamColorToken color;
  final Player? captain;
  final List<Player> members;
  final int score;

  MatchTeam copyWith({int? score}) => MatchTeam(
        color: color,
        captain: captain,
        members: members,
        score: score ?? this.score,
      );
}

/// 투표 옵션 한 개.
class VoteOption {
  const VoteOption({
    required this.label,
    required this.count,
    this.selected = false,
  });

  final String label;
  final int count;
  final bool selected;
}

/// 투표 주제(날짜/장소/시간 등).
class VoteTopic {
  const VoteTopic({
    required this.title,
    required this.icon,
    this.subtitle,
    required this.options,
  });

  final String title;
  final String icon;
  final String? subtitle;
  final List<VoteOption> options;
}

/// 경기 결과 요약.
class MatchResult {
  const MatchResult({
    required this.title,
    required this.scoreLine,
    required this.ranking,
  });

  final String title;

  /// 예: "2:1:0"
  final String scoreLine;

  /// 순위 표기 리스트 (예: "🥇 Blue Team (승)").
  final List<String> ranking;
}

/// 채팅 메시지.
class ChatMessage {
  const ChatMessage({
    required this.senderName,
    required this.senderInitials,
    required this.text,
    required this.time,
    required this.isMine,
  });

  final String senderName;
  final String senderInitials;
  final String text;
  final String time;
  final bool isMine;
}

/// 개인 통계.
class PlayerStats {
  const PlayerStats({
    required this.totalMatches,
    required this.totalGoals,
    required this.winRate,
  });

  final int totalMatches;
  final int totalGoals;
  final int winRate; // 백분율
}
