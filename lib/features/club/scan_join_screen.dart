import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/widgets.dart';
import '../../data/club_repository.dart';
import '../auth/auth_providers.dart';
import 'club_providers.dart';

/// QR 스캔으로 동호회에 가입하는 화면. QR에 담긴 초대코드를 읽어 가입한다.
class ScanJoinScreen extends ConsumerStatefulWidget {
  const ScanJoinScreen({super.key});

  @override
  ConsumerState<ScanJoinScreen> createState() => _ScanJoinScreenState();
}

class _ScanJoinScreenState extends ConsumerState<ScanJoinScreen> {
  bool _handled = false;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled || capture.barcodes.isEmpty) return;
    final code = capture.barcodes.first.rawValue;
    if (code == null || code.trim().isEmpty) return;

    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    setState(() => _handled = true);
    try {
      final club = await ref
          .read(clubRepositoryProvider)
          .joinByInviteCode(code: code, uid: user.uid);
      ref.read(selectedClubIdProvider.notifier).state = club.id;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${club.name}" 동호회에 가입했어요.')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
        setState(() => _handled = false); // 다시 스캔 가능
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GradientAppBar(title: 'QR 스캔 가입'),
      body: Stack(
        alignment: Alignment.center,
        children: [
          MobileScanner(
            onDetect: _onDetect,
            errorBuilder: (context, error, child) => _CameraError(error: error),
          ),
          // 조준 가이드
          Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          const Positioned(
            bottom: 40,
            child: Text(
              '초대 QR을 사각형 안에 맞춰주세요',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                shadows: [Shadow(color: Colors.black, blurRadius: 6)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off, color: Colors.white, size: 48),
              const SizedBox(height: 12),
              const Text('카메라를 사용할 수 없습니다',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              const Text(
                '설정에서 카메라 권한을 허용했는지 확인해주세요.\n'
                '(초대 코드 직접 입력으로도 가입할 수 있어요)',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: '뒤로',
                expand: false,
                onPressed: () => Navigator.of(context).maybePop(),
                background: AppColors.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
