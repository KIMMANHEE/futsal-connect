import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `clubs/{clubId}/schedules/{id}` 문서에 대응하는 경기 일정.
///
/// 투표(참여 여부)와 별개로, 확정된 경기의 일시·장소를 등록/관리한다.
class MatchSchedule {
  const MatchSchedule({
    required this.id,
    required this.clubId,
    required this.title,
    required this.dateTime,
    required this.place,
    required this.memo,
    required this.createdBy,
    required this.createdByName,
    this.createdAt,
  });

  final String id;
  final String clubId;
  final String title;

  /// 경기 일시.
  final DateTime dateTime;
  final String place;
  final String memo;
  final String createdBy;
  final String createdByName;
  final DateTime? createdAt;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  /// "8/15 (금) 19:00" 형식의 일시 라벨.
  String get dateTimeLabel {
    final d = dateTime;
    final w = _weekdays[d.weekday - 1];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.month}/${d.day} ($w) $hh:$mm';
  }

  /// 아직 지나지 않은(예정된) 경기인지.
  bool get isUpcoming => dateTime.isAfter(DateTime.now());

  factory MatchSchedule.fromDoc(
      String clubId, String id, Map<String, dynamic> map) {
    return MatchSchedule(
      id: id,
      clubId: clubId,
      title: (map['title'] as String?) ?? '',
      dateTime:
          (map['dateTime'] as Timestamp?)?.toDate() ?? DateTime(2000),
      place: (map['place'] as String?) ?? '',
      memo: (map['memo'] as String?) ?? '',
      createdBy: (map['createdBy'] as String?) ?? '',
      createdByName: (map['createdByName'] as String?) ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
