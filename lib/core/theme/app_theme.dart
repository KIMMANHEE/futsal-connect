import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// 라이트/다크 [ThemeData]를 생성한다.
class AppTheme {
  const AppTheme._();

  static ThemeData get light => _build(
        brightness: Brightness.light,
        bgPrimary: AppColors.lightBgPrimary,
        bgSecondary: AppColors.lightBgSecondary,
        textPrimary: AppColors.lightTextPrimary,
        textSecondary: AppColors.lightTextSecondary,
        border: AppColors.lightBorder,
      );

  static ThemeData get dark => _build(
        brightness: Brightness.dark,
        bgPrimary: AppColors.darkBgPrimary,
        bgSecondary: AppColors.darkBgSecondary,
        textPrimary: AppColors.darkTextPrimary,
        textSecondary: AppColors.darkTextSecondary,
        border: AppColors.darkBorder,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color bgPrimary,
    required Color bgSecondary,
    required Color textPrimary,
    required Color textSecondary,
    required Color border,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      brightness: brightness,
    ).copyWith(
      primary: AppColors.accent,
      surface: bgPrimary,
      error: AppColors.error,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bgPrimary,
      dividerColor: border,
      textTheme: AppTypography.textTheme(textPrimary, textSecondary),
      // 커스텀 토큰을 위젯에서 꺼내 쓰기 위한 확장.
      extensions: [
        AppPalette(
          bgPrimary: bgPrimary,
          bgSecondary: bgSecondary,
          textPrimary: textPrimary,
          textSecondary: textSecondary,
          border: border,
        ),
      ],
    );
  }
}

/// 프로토타입의 배경/텍스트/보더 토큰을 위젯에서 참조하기 위한 ThemeExtension.
///
/// 사용: `Theme.of(context).palette.bgSecondary`
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bgPrimary,
    required this.bgSecondary,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
  });

  final Color bgPrimary;
  final Color bgSecondary;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;

  @override
  AppPalette copyWith({
    Color? bgPrimary,
    Color? bgSecondary,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
  }) {
    return AppPalette(
      bgPrimary: bgPrimary ?? this.bgPrimary,
      bgSecondary: bgSecondary ?? this.bgSecondary,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bgPrimary: Color.lerp(bgPrimary, other.bgPrimary, t)!,
      bgSecondary: Color.lerp(bgSecondary, other.bgSecondary, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

/// `Theme.of(context).palette` 단축 접근자.
extension AppPaletteX on ThemeData {
  AppPalette get palette => extension<AppPalette>()!;
}
