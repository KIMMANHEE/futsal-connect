import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// 화면 공통 헤더(AppBar) — 그라데이션 배경 + 우측 액션 (프로토타입 `.header`).
class GradientAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GradientAppBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.centerTitle = false,
    this.leading,
  });

  final String title;
  final List<Widget> actions;
  final bool centerTitle;
  final Widget? leading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(title),
      centerTitle: centerTitle,
      leading: leading,
      actions: actions,
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 24,
        fontWeight: FontWeight.w700,
      ),
      foregroundColor: Colors.white,
      iconTheme: const IconThemeData(color: Colors.white),
      flexibleSpace: const DecoratedBox(
        decoration: BoxDecoration(gradient: AppColors.headerGradient),
      ),
      backgroundColor: Colors.transparent,
      elevation: 2,
    );
  }
}

/// 헤더 우측 반투명 아이콘 버튼 (프로토타입 `.icon-btn`).
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({super.key, required this.icon, this.onPressed});

  final String icon; // 이모지
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        // 흰색 20% 투명도 (0x33 ≈ 0.2). 버전별 withOpacity/withValues 차이를 피하려 리터럴 사용.
        color: const Color(0x33FFFFFF),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(child: Text(icon, style: const TextStyle(fontSize: 18))),
          ),
        ),
      ),
    );
  }
}

/// 대문자 섹션 헤더 (프로토타입 `.section-title`).
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.topMargin = 16});

  final String text;
  final double topMargin;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Padding(
      padding: EdgeInsets.only(top: topMargin, bottom: 12),
      child: Opacity(
        opacity: 0.7,
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: palette.textPrimary,
          ),
        ),
      ),
    );
  }
}

/// 왼쪽에 컬러 강조 바가 있는 둥근 컨테이너.
///
/// Flutter는 비균일 `Border`(예: 왼쪽만)와 `borderRadius`를 함께 쓸 수 없어
/// assertion이 발생한다. 그래서 4px 컬러 바를 실제 위젯으로 그리고
/// [ClipRRect]로 모서리를 둥글린다. 프로토타입의 `border-left` + `border-radius`
/// 조합(`.team-card`, `.vote-card`, `.score-team`)에 대응한다.
class LeftAccentContainer extends StatelessWidget {
  const LeftAccentContainer({
    super.key,
    required this.accent,
    required this.background,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 12,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  final Color accent;
  final Color background;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: accent),
              Expanded(
                child: Container(
                  color: background,
                  padding: padding,
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 기본 카드 컨테이너 (프로토타입 `.card`).
///
/// [leftBorderColor]가 주어지면 왼쪽 컬러 바가 있는 카드로 렌더한다.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.leftBorderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? leftBorderColor;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;

    if (leftBorderColor != null) {
      return LeftAccentContainer(
        accent: leftBorderColor!,
        background: palette.bgSecondary,
        padding: padding,
        child: child,
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// 원형 이니셜/이모지 아바타 (프로토타입 `.avatar`).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.label,
    this.size = 40,
    this.color = AppColors.accent,
    this.imageUrl,
  });

  final String label;
  final double size;
  final Color color;

  /// 있으면 이 이미지를 원형으로 표시하고, 없으면 [label] 이니셜을 표시한다.
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        image: hasImage
            ? DecorationImage(
                image: NetworkImage(imageUrl!), fit: BoxFit.cover)
            : null,
      ),
      child: hasImage
          ? null
          : Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.4,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}

/// 라벨이 붙은 입력 필드 (프로토타입 `.input-group`).
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.hint,
    this.initialValue,
    this.obscureText = false,
    this.keyboardType,
  });

  final String label;
  final String? hint;
  final String? initialValue;
  final bool obscureText;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            initialValue: initialValue,
            obscureText: obscureText,
            keyboardType: keyboardType,
            style: TextStyle(fontSize: 14, color: palette.textPrimary),
            decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: palette.bgPrimary,
              contentPadding: const EdgeInsets.all(12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
