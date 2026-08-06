import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// 타이포그래피 토큰 (기획서 §7.4).
///
/// 폰트는 Roboto(Android 기준)를 사용하며, iOS에서는 시스템 폰트로 자연스럽게
/// 대체된다. 색상은 지정하지 않고 [TextTheme]에서 모드별로 주입한다.
class AppTypography {
  const AppTypography._();

  static TextStyle get heading1 =>
      GoogleFonts.roboto(fontSize: 28, fontWeight: FontWeight.w500);

  static TextStyle get heading2 =>
      GoogleFonts.roboto(fontSize: 24, fontWeight: FontWeight.w500);

  static TextStyle get heading3 =>
      GoogleFonts.roboto(fontSize: 20, fontWeight: FontWeight.w500);

  static TextStyle get body =>
      GoogleFonts.roboto(fontSize: 16, fontWeight: FontWeight.w400);

  static TextStyle get caption =>
      GoogleFonts.roboto(fontSize: 14, fontWeight: FontWeight.w400);

  static TextStyle get small =>
      GoogleFonts.roboto(fontSize: 12, fontWeight: FontWeight.w400);

  /// 헤더(AppBar) 타이틀: 24 / w700 (프로토타입 `.header h1`).
  static TextStyle get headerTitle =>
      GoogleFonts.roboto(fontSize: 24, fontWeight: FontWeight.w700);

  /// Material [TextTheme] 구성. 색상은 테마에서 apply로 덮어쓴다.
  static TextTheme textTheme(Color primary, Color secondary) {
    return TextTheme(
      displaySmall: heading1.copyWith(color: primary),
      headlineMedium: heading2.copyWith(color: primary),
      headlineSmall: heading3.copyWith(color: primary),
      bodyLarge: body.copyWith(color: primary),
      bodyMedium: caption.copyWith(color: primary),
      bodySmall: small.copyWith(color: secondary),
    );
  }
}
