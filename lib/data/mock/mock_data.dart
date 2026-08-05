import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../models/models.dart';

/// 1단계 목업 데이터.
///
/// 프로토타입 화면에 등장하는 값을 그대로 옮겨 담았다.
/// 2단계에서 Firestore 리포지토리로 교체될 예정이므로,
/// 화면은 이 provider들만 참조하고 상수를 직접 쓰지 않는다.
class MockData {
  const MockData._();

  static const currentUser = Player(
    id: 'me',
    name: '김축구',
    initials: 'KJ',
    position: Position.defender,
    foot: Foot.right,
    heightCm: 178,
    weightKg: 72,
    ageYears: 27,
  );

  static const roster = <Player>[
    currentUser,
    Player(
      id: 'p2',
      name: '이축협',
      initials: 'LC',
      position: Position.midfielder,
      foot: Foot.both,
      heightCm: 182,
    ),
    Player(
      id: 'p3',
      name: '박경기',
      initials: 'PK',
      position: Position.forward,
      foot: Foot.left,
      heightCm: 175,
    ),
    Player(
      id: 'p4',
      name: '정민준',
      initials: 'JM',
      position: Position.midfielder,
      foot: Foot.right,
      heightCm: 180,
    ),
  ];

  static const teams = <MatchTeam>[
    MatchTeam(color: TeamColorToken.blue, score: 3),
    MatchTeam(color: TeamColorToken.yellow, score: 1),
    MatchTeam(color: TeamColorToken.red, score: 2),
  ];

  static const voteTopics = <VoteTopic>[
    VoteTopic(
      title: '날짜 및 시간',
      icon: '📅',
      subtitle: '수요일, 2025년 1월 15일 19:00',
      options: [
        VoteOption(label: '✓ 참여', count: 18, selected: true),
        VoteOption(label: '✗ 불참', count: 5),
        VoteOption(label: '? 미정', count: 2),
      ],
    ),
    VoteTopic(
      title: '장소',
      icon: '📍',
      subtitle: '강남 풋살장 A코트',
      options: [
        VoteOption(label: 'A코트', count: 12, selected: true),
        VoteOption(label: 'B코트', count: 6),
        VoteOption(label: 'C코트', count: 7),
      ],
    ),
    VoteTopic(
      title: '진행시간',
      icon: '⏱️',
      options: [
        VoteOption(label: '30분', count: 5),
        VoteOption(label: '40분', count: 20, selected: true),
      ],
    ),
  ];

  static const recentMatch = MatchResult(
    title: '1/8 경기 결과',
    scoreLine: '2:1:0',
    ranking: [
      '🥇 Blue Team (승)',
      '🥈 Yellow Team',
      '🥉 Red Team',
    ],
  );

  static const chatMessages = <ChatMessage>[
    ChatMessage(
      senderName: '이축협',
      senderInitials: 'LC',
      text: '오늘 경기 좋았어요!',
      time: '13:45',
      isMine: false,
    ),
    ChatMessage(
      senderName: '박경기',
      senderInitials: 'PK',
      text: '다음주도 참여합니다 👍',
      time: '13:52',
      isMine: false,
    ),
    ChatMessage(
      senderName: '김축구',
      senderInitials: 'KJ',
      text: '화이팅! 모두 수고했어요',
      time: '14:02',
      isMine: true,
    ),
  ];

  static const stats = PlayerStats(
    totalMatches: 24,
    totalGoals: 18,
    winRate: 75,
  );
}

// ── Riverpod providers ──────────────────────────────────────────────────────

final currentUserProvider = Provider<Player>((ref) => MockData.currentUser);
final rosterProvider = Provider<List<Player>>((ref) => MockData.roster);
final teamsProvider = Provider<List<MatchTeam>>((ref) => MockData.teams);
final voteTopicsProvider =
    Provider<List<VoteTopic>>((ref) => MockData.voteTopics);
final recentMatchProvider =
    Provider<MatchResult>((ref) => MockData.recentMatch);
final chatMessagesProvider =
    Provider<List<ChatMessage>>((ref) => MockData.chatMessages);
final playerStatsProvider = Provider<PlayerStats>((ref) => MockData.stats);
