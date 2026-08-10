import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/theme/app_colors.dart';

/// Firestore `clubs/{clubId}/rps/current` 문서에 대응하는 가위바위보 결과.
///
/// 한 명이 "가위바위보!"를 누르면 순서/손모양을 뽑아 이 문서에 기록하고,
/// 같은 동호회원들의 화면이 실시간으로 같은 결과를 재생한다.
/// [nonce]가 바뀌면 새 판으로 인식해 카운트다운을 다시 재생한다.
class RpsResult {
  const RpsResult({
    required this.order,
    required this.hands,
    required this.drawnByName,
    required this.nonce,
  });

  /// 1등 → 3등 순서.
  final List<TeamColorToken> order;

  /// 팀별 손모양(연출용).
  final Map<TeamColorToken, String> hands;
  final String drawnByName;

  /// 새 판을 구분하는 값(밀리초 타임스탬프).
  final int nonce;

  Map<String, dynamic> toMap() => {
        'order': order.map((t) => t.name).toList(),
        'hands': {for (final e in hands.entries) e.key.name: e.value},
        'drawnByName': drawnByName,
        'nonce': nonce,
        'createdAt': FieldValue.serverTimestamp(),
      };

  static TeamColorToken _parse(String n) => TeamColorToken.values
      .firstWhere((t) => t.name == n, orElse: () => TeamColorToken.blue);

  factory RpsResult.fromMap(Map<String, dynamic> map) {
    final rawOrder = (map['order'] as List?) ?? const [];
    final order = rawOrder.whereType<String>().map(_parse).toList();
    final rawHands = (map['hands'] as Map?) ?? const {};
    final hands = <TeamColorToken, String>{};
    rawHands.forEach((k, v) {
      if (k is String && v is String) hands[_parse(k)] = v;
    });
    return RpsResult(
      order: order,
      hands: hands,
      drawnByName: (map['drawnByName'] as String?) ?? '',
      nonce: (map['nonce'] as num?)?.toInt() ?? 0,
    );
  }
}
