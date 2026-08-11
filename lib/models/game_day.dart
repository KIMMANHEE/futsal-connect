import 'package:cloud_firestore/cloud_firestore.dart';

import 'draft.dart';
import 'fee.dart';
import 'match_vote.dart' show VoteChoice;

/// 경기 세션 진행 단계.
enum GameDayStatus {
  voting('출석 투표'),
  locked('투표 마감'),
  drafting('팀 편성'),
  playing('경기 중'),
  done('경기 종료');

  const GameDayStatus(this.label);
  final String label;

  static GameDayStatus parse(String? v) {
    for (final s in GameDayStatus.values) {
      if (s.name == v) return s;
    }
    return GameDayStatus.voting;
  }
}

/// 팀 수 제안 결과(참석 인원 기반).
class TeamSuggestion {
  const TeamSuggestion(this.teamCount, this.note);
  final int teamCount;
  final String note;
}

/// Firestore `clubs/{clubId}/gamedays/{id}` — 한 주 경기 세션.
///
/// 출석 투표 → 팀 편성 → 경기 → 정산으로 이어지는 흐름의 컨테이너.
/// (B단계에서는 출석 투표/마감/팀 수 제안까지 다룬다.)
class GameDay {
  const GameDay({
    required this.id,
    required this.clubId,
    required this.title,
    required this.dateTime,
    required this.place,
    this.memo = '',
    required this.status,
    required this.attendance,
    this.teamCount,
    this.mercenaries = const [],
    this.draft,
    this.fee,
    this.payments = const {},
    required this.createdBy,
    required this.createdByName,
    this.createdAt,
  });

  final String id;
  final String clubId;
  final String title;
  final DateTime dateTime;
  final String place;

  /// 세션 메모(선택).
  final String memo;
  final GameDayStatus status;

  /// uid -> VoteChoice.name
  final Map<String, String> attendance;

  /// 확정 팀 수(회장이 설정, 없으면 제안값 사용).
  final int? teamCount;

  /// 용병(계정 없는 임시 인원).
  final List<Mercenary> mercenaries;

  /// 가위바위보 드래프트 상태(시작 전이면 null).
  final Draft? draft;

  /// 순위별 구장비 설정(없으면 null).
  final FeeSettings? fee;

  /// ref(uid/용병id) -> 납부 상태.
  final Map<String, Payment> payments;
  final String createdBy;
  final String createdByName;
  final DateTime? createdAt;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  String get dateTimeLabel {
    final d = dateTime;
    final w = _weekdays[d.weekday - 1];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.month}/${d.day} ($w) $hh:$mm';
  }

  bool get isUpcoming => dateTime.isAfter(DateTime.now());

  VoteChoice? choiceOf(String uid) {
    final v = attendance[uid];
    if (v == null) return null;
    for (final c in VoteChoice.values) {
      if (c.name == v) return c;
    }
    return null;
  }

  int countOf(VoteChoice choice) =>
      attendance.values.where((v) => v == choice.name).length;

  /// 참석(join)으로 응답한 uid 목록.
  List<String> get attendeeUids => attendance.entries
      .where((e) => e.value == VoteChoice.join.name)
      .map((e) => e.key)
      .toList();

  int get joinCount => attendeeUids.length;

  /// 참석 인원 기준 팀 수/진행 방식 제안(기획서 §5).
  TeamSuggestion get suggestion {
    final n = joinCount;
    if (n >= 18) return const TeamSuggestion(3, '3팀 6:6:6 (균등)');
    if (n >= 15) return const TeamSuggestion(3, '3팀 · 부족분은 다른 팀에서 골키퍼 지원');
    if (n >= 13) return const TeamSuggestion(3, '3팀 · 용병으로 채우고 골키퍼 지원');
    if (n == 12) return const TeamSuggestion(2, '2팀 6:6 (균등)');
    return const TeamSuggestion(2, '2팀 · 용병으로 6:6 구성');
  }

  /// ref(회원 uid 또는 용병 id)의 표시 이름. 회원은 [memberName]으로 조회.
  String nameOfRef(String ref, String Function(String uid) memberName) {
    for (final m in mercenaries) {
      if (m.id == ref) return m.name;
    }
    return memberName(ref);
  }

  factory GameDay.fromDoc(String clubId, String id, Map<String, dynamic> map) {
    final raw = (map['attendance'] as Map?) ?? const {};
    final attendance = <String, String>{};
    raw.forEach((k, v) {
      if (k is String && v is String) attendance[k] = v;
    });
    final rawMercs = (map['mercenaries'] as List?) ?? const [];
    final mercs = rawMercs
        .whereType<Map>()
        .map((m) => Mercenary.fromMap(Map<String, dynamic>.from(m)))
        .toList();
    final rawDraft = map['draft'];
    final draft = rawDraft is Map
        ? Draft.fromMap(Map<String, dynamic>.from(rawDraft))
        : null;
    final rawFee = map['fee'];
    final fee = rawFee is Map
        ? FeeSettings.fromMap(Map<String, dynamic>.from(rawFee))
        : null;
    final payments = <String, Payment>{};
    (map['payments'] as Map?)?.forEach((k, v) {
      if (k is String && v is Map) {
        payments[k] = Payment.fromMap(Map<String, dynamic>.from(v));
      }
    });
    return GameDay(
      id: id,
      clubId: clubId,
      title: (map['title'] as String?) ?? '정기 경기',
      dateTime: (map['dateTime'] as Timestamp?)?.toDate() ?? DateTime(2000),
      place: (map['place'] as String?) ?? '',
      memo: (map['memo'] as String?) ?? '',
      status: GameDayStatus.parse(map['status'] as String?),
      attendance: attendance,
      teamCount: (map['teamCount'] as num?)?.toInt(),
      mercenaries: mercs,
      draft: draft,
      fee: fee,
      payments: payments,
      createdBy: (map['createdBy'] as String?) ?? '',
      createdByName: (map['createdByName'] as String?) ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
