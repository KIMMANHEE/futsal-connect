import 'package:flutter/material.dart';

/// 앱 전역 색상 토큰.
///
/// 기획서 §7.4 및 UI 프로토타입의 CSS 변수와 1:1로 일치한다.
/// 팀 색상과 상태 색상은 라이트/다크 공통이며,
/// 배경/텍스트/보더는 모드별로 다른 값을 사용한다.
class AppColors {
  const AppColors._();

  // 팀 색상 (공통)
  static const Color blueTeam = Color(0xFF185FA5);
  static const Color yellowTeam = Color(0xFF854F0B);
  static const Color redTeam = Color(0xFFA32D2D);

  // 상태/강조 색상 (공통)
  static const Color accent = Color(0xFF2196F3);
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFFC107);
  static const Color error = Color(0xFFF44336);

  // 라이트 모드
  static const Color lightBgPrimary = Color(0xFFFFFFFF);
  static const Color lightBgSecondary = Color(0xFFF5F5F5);
  static const Color lightTextPrimary = Color(0xFF1A1A1A);
  static const Color lightTextSecondary = Color(0xFF666666);
  static const Color lightBorder = Color(0xFFE0E0E0);

  // 다크 모드
  static const Color darkBgPrimary = Color(0xFF1A1A1A);
  static const Color darkBgSecondary = Color(0xFF2D2D2D);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFBBBBBB);
  static const Color darkBorder = Color(0xFF444444);

  /// 헤더 그라데이션 (#185FA5 → #2196F3).
  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [blueTeam, accent],
  );

  /// 팀 색상 열거값에 대응하는 [Color].
  static Color ofTeam(TeamColorToken token) {
    switch (token) {
      case TeamColorToken.blue:
        return blueTeam;
      case TeamColorToken.yellow:
        return yellowTeam;
      case TeamColorToken.red:
        return redTeam;
    }
  }
}

/// 파랑/노랑/빨강 3팀 색상 구분용 토큰.
enum TeamColorToken { blue, yellow, red }
