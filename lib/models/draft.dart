import '../core/theme/app_colors.dart';

/// 계정 없는 임시 인원(용병). 세션 범위에서만 존재.
class Mercenary {
  const Mercenary({required this.id, required this.name});
  final String id;
  final String name;

  Map<String, dynamic> toMap() => {'id': id, 'name': name};

  factory Mercenary.fromMap(Map<String, dynamic> m) => Mercenary(
        id: (m['id'] as String?) ?? '',
        name: (m['name'] as String?) ?? '용병',
      );

  bool get isMercenary => true;
}

/// 드래프트 진행 단계.
enum DraftPhase {
  setup, // 주장 지명
  rps, // 가위바위보 대기
  picking, // 순서대로 팀원 지명 중
  done; // 팀 확정

  static DraftPhase parse(String? v) {
    for (final p in DraftPhase.values) {
      if (p.name == v) return p;
    }
    return DraftPhase.setup;
  }
}

/// 팀 색 순서(팀 수만큼 앞에서 사용).
const draftColorOrder = <TeamColorToken>[
  TeamColorToken.yellow,
  TeamColorToken.blue,
  TeamColorToken.red,
];

/// 가위바위보 드래프트 상태. gameday 문서의 `draft` 맵에 저장한다.
class Draft {
  const Draft({
    required this.colors,
    required this.pool,
    required this.teams,
    required this.rpsOrder,
    required this.rpsHands,
    required this.rpsNonce,
    required this.turn,
    required this.phase,
    required this.round,
  });

  /// 팀색 이름(yellow/blue/red) -> 주장 uid.
  final Map<String, String> colors;

  /// 남은 지명 대상(회원 uid 또는 용병 id).
  final List<String> pool;

  /// 팀색 이름 -> 지명된 팀원 ref 목록(주장 제외).
  final Map<String, List<String>> teams;

  /// 이번 라운드 가위바위보 순위(주장 uid, 1위→).
  final List<String> rpsOrder;

  /// 주장 uid -> 손모양(연출).
  final Map<String, String> rpsHands;
  final int rpsNonce;

  /// 현재 지명 순번(rpsOrder 인덱스).
  final int turn;
  final DraftPhase phase;
  final int round;

  int get teamCount => colors.length;

  /// 현재 지명권을 가진 주장 uid(없으면 null).
  String? get currentCaptain =>
      phase == DraftPhase.picking && turn >= 0 && turn < rpsOrder.length
          ? rpsOrder[turn]
          : null;

  /// captainUid의 팀색 토큰.
  TeamColorToken? colorTokenOfCaptain(String uid) {
    for (final e in colors.entries) {
      if (e.value == uid) return _token(e.key);
    }
    return null;
  }

  static TeamColorToken _token(String key) => TeamColorToken.values
      .firstWhere((t) => t.name == key, orElse: () => TeamColorToken.blue);

  Draft copyWith({
    Map<String, String>? colors,
    List<String>? pool,
    Map<String, List<String>>? teams,
    List<String>? rpsOrder,
    Map<String, String>? rpsHands,
    int? rpsNonce,
    int? turn,
    DraftPhase? phase,
    int? round,
  }) {
    return Draft(
      colors: colors ?? this.colors,
      pool: pool ?? this.pool,
      teams: teams ?? this.teams,
      rpsOrder: rpsOrder ?? this.rpsOrder,
      rpsHands: rpsHands ?? this.rpsHands,
      rpsNonce: rpsNonce ?? this.rpsNonce,
      turn: turn ?? this.turn,
      phase: phase ?? this.phase,
      round: round ?? this.round,
    );
  }

  /// 가위바위보 결과를 반영해 지명 단계로 전환.
  Draft withRps(List<String> order, Map<String, String> hands, int nonce) {
    return copyWith(
      rpsOrder: order,
      rpsHands: hands,
      rpsNonce: nonce,
      turn: 0,
      phase: DraftPhase.picking,
    );
  }

  /// 현재 주장이 [ref]를 지명. 팀에 추가하고 순번을 넘긴다.
  Draft pick(String ref) {
    final cap = currentCaptain;
    if (cap == null) return this;
    final color = _colorKeyOfCaptain(cap);
    if (color == null) return this;
    final newTeams = _cloneTeams();
    (newTeams[color] ??= []).add(ref);
    final newPool = [...pool]..remove(ref);
    return _advance(newPool, newTeams);
  }

  /// 현재 주장이 지명을 건너뛴다(팀 마감).
  Draft skip() {
    if (currentCaptain == null) return this;
    return _advance([...pool], _cloneTeams());
  }

  /// 순번을 넘기고, 라운드/단계를 갱신한다.
  Draft _advance(List<String> newPool, Map<String, List<String>> newTeams) {
    if (newPool.isEmpty) {
      return copyWith(
          pool: newPool, teams: newTeams, phase: DraftPhase.done);
    }
    final nextTurn = turn + 1;
    if (nextTurn >= rpsOrder.length) {
      // 라운드 종료 → 다음 라운드 가위바위보 대기.
      return copyWith(
        pool: newPool,
        teams: newTeams,
        turn: 0,
        round: round + 1,
        phase: DraftPhase.rps,
        rpsOrder: const [],
        rpsHands: const {},
      );
    }
    return copyWith(pool: newPool, teams: newTeams, turn: nextTurn);
  }

  String? _colorKeyOfCaptain(String uid) {
    for (final e in colors.entries) {
      if (e.value == uid) return e.key;
    }
    return null;
  }

  Map<String, List<String>> _cloneTeams() =>
      {for (final e in teams.entries) e.key: [...e.value]};

  Map<String, dynamic> toMap() => {
        'colors': colors,
        'pool': pool,
        'teams': teams,
        'rpsOrder': rpsOrder,
        'rpsHands': rpsHands,
        'rpsNonce': rpsNonce,
        'turn': turn,
        'phase': phase.name,
        'round': round,
      };

  factory Draft.fromMap(Map<String, dynamic> m) {
    Map<String, String> strMap(Object? v) {
      final out = <String, String>{};
      (v as Map?)?.forEach((k, val) {
        if (k is String && val is String) out[k] = val;
      });
      return out;
    }

    List<String> strList(Object? v) =>
        (v as List?)?.whereType<String>().toList() ?? <String>[];

    final rawTeams = (m['teams'] as Map?) ?? const {};
    final teams = <String, List<String>>{};
    rawTeams.forEach((k, v) {
      if (k is String) teams[k] = (v as List?)?.whereType<String>().toList() ?? [];
    });

    return Draft(
      colors: strMap(m['colors']),
      pool: strList(m['pool']),
      teams: teams,
      rpsOrder: strList(m['rpsOrder']),
      rpsHands: strMap(m['rpsHands']),
      rpsNonce: (m['rpsNonce'] as num?)?.toInt() ?? 0,
      turn: (m['turn'] as num?)?.toInt() ?? 0,
      phase: DraftPhase.parse(m['phase'] as String?),
      round: (m['round'] as num?)?.toInt() ?? 1,
    );
  }
}
