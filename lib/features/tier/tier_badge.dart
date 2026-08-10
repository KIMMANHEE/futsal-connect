import 'package:flutter/material.dart';

import '../../models/tier.dart';

/// 등급 라벨을 대분류 색으로 표시하는 작은 배지.
class TierBadge extends StatelessWidget {
  const TierBadge({super.key, required this.level, this.compact = false});

  /// 표시할 등급 레벨(1~11).
  final int level;

  /// true면 대분류만(예: "아마추어") 표시.
  final bool compact;

  // 대분류별 (텍스트/테두리, 배경) 색. 버전 의존적 opacity API를 피하려고
  // 반투명 값을 ARGB 상수로 직접 정의한다.
  static const _grey = Color(0xFF9E9E9E); // 비기너
  static const _blue = Color(0xFF2196F3); // 아마추어
  static const _purple = Color(0xFF7E57C2); // 세미프로
  static const _gold = Color(0xFFF5A623); // 프로

  static (Color, Color) _colorsOf(int level) {
    if (level <= 3) return (_grey, Color(0x269E9E9E));
    if (level <= 8) return (_blue, Color(0x262196F3));
    if (level <= 10) return (_purple, Color(0x267E57C2));
    return (_gold, Color(0x26F5A623));
  }

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = _colorsOf(level);
    final text = compact ? Tier.category(level) : Tier.label(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg),
      ),
      child: Text(
        text,
        style: TextStyle(
            fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
