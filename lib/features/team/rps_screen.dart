import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// 가위바위보 화면 (프로토타입 `rps-screen`).
///
/// 상단 카운트다운(펄스 애니메이션), 중앙 3개 손 버튼.
class RpsScreen extends StatefulWidget {
  const RpsScreen({super.key});

  @override
  State<RpsScreen> createState() => _RpsScreenState();
}

class _RpsScreenState extends State<RpsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  Timer? _countdownTimer;
  int _countdown = 3;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _countdown = _countdown > 0 ? _countdown - 1 : 3);
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Scaffold(
      appBar: const GradientAppBar(title: '가위바위보'),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('주장 선택: 시간초 임박',
                style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            const SizedBox(height: 8),
            FadeTransition(
              opacity: Tween<double>(begin: 1, end: 0.5).animate(_pulse),
              child: Text(
                '$_countdown',
                style: const TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _RpsButton(emoji: '✋', onTap: () => _pick(context)),
                const SizedBox(width: 16),
                _RpsButton(emoji: '✊', onTap: () => _pick(context)),
                const SizedBox(width: 16),
                _RpsButton(emoji: '✌️', onTap: () => _pick(context)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _pick(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('선택 완료! (목업)')),
    );
  }
}

/// 가위바위보 버튼 (프로토타입 `.rps-btn`) — 탭 시 확대.
class _RpsButton extends StatefulWidget {
  const _RpsButton({required this.emoji, required this.onTap});

  final String emoji;
  final VoidCallback onTap;

  @override
  State<_RpsButton> createState() => _RpsButtonState();
}

class _RpsButtonState extends State<_RpsButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 1.1 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: Opacity(
          opacity: _pressed ? 1 : 0.7,
          child: Text(widget.emoji, style: const TextStyle(fontSize: 48)),
        ),
      ),
    );
  }
}
