import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/fcm/fcm_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/storage_repository.dart';
import '../../data/user_repository.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import '../scoring/scoring_providers.dart';

/// 프로필 & 통계 화면 (프로토타입 `profile-screen`) — 탭6 Profile.
///
/// 헤더는 Firestore 사용자 프로필을, 통계는 현재 동호회의 경기 기록에서 계산한
/// 값(누적 경기·팀별 전적)을 표시한다. 로그아웃은 Firebase signOut을 호출한다.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Theme.of(context).palette;
    final user = ref.watch(authStateProvider).valueOrNull;
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final club = ref.watch(currentClubProvider);
    final stats = ref.watch(clubStatsProvider);
    final myStats = ref.watch(myMatchStatsProvider);
    final loading = ref.watch(authControllerProvider).isLoading;
    // 이메일 로그인 사용자는 탈퇴 시 비밀번호 재확인이 필요하다.
    final needsPassword =
        user?.providerData.any((p) => p.providerId == 'password') ?? false;

    final displayName = (profile?.name.isNotEmpty ?? false)
        ? profile!.name
        : (user?.displayName?.isNotEmpty ?? false)
            ? user!.displayName!
            : '사용자';
    final email = profile?.email ?? user?.email ?? '';
    final initials = (displayName.length >= 2
            ? displayName.substring(0, 2)
            : displayName)
        .toUpperCase();

    return Scaffold(
      appBar: const GradientAppBar(title: '프로필'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Column(
              children: [
                _ProfileAvatar(
                  uid: user?.uid,
                  initials: initials,
                  photoUrl: profile?.photoUrl,
                ),
                const SizedBox(height: 8),
                Text(displayName,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 18)),
                if (email.isNotEmpty)
                  Text(email,
                      style: TextStyle(
                          fontSize: 13, color: palette.textSecondary)),
                if (profile != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(profile.metaLine,
                        style: TextStyle(
                            fontSize: 13, color: palette.textSecondary)),
                  ),
              ],
            ),
          ),
          if (club != null) ...[
            const SectionTitle('내 기록'),
            Row(
              children: [
                Expanded(
                    child: _MiniStat(
                        value: '${myStats.played}', label: '참여 경기')),
                const SizedBox(width: 12),
                Expanded(
                    child: _MiniStat(value: '${myStats.wins}', label: '승')),
                const SizedBox(width: 12),
                Expanded(
                    child: _MiniStat(
                        value: '${myStats.winRate}%', label: '승률')),
              ],
            ),
            if (myStats.played == 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('팀 구성에서 팀을 나눈 뒤 경기를 저장하면 개인 기록이 쌓여요.',
                    style: TextStyle(
                        fontSize: 12, color: palette.textSecondary)),
              ),
          ],
          SectionTitle(club == null ? '통계' : '${club.name} 통계'),
          if (club == null)
            Text('동호회에 참여하면 경기 통계가 표시됩니다.',
                style: TextStyle(fontSize: 13, color: palette.textSecondary))
          else
            StatCard(value: '${stats.totalMatches}', label: '누적 경기'),
          const SizedBox(height: 24),
          if (club != null) ...[
            SecondaryButton(
              label: '회원 등급 평가',
              onPressed: () => context.push('/tiers'),
            ),
            const SizedBox(height: 8),
          ],
          SecondaryButton(
            label: '프로필 수정',
            onPressed: () => context.push('/profile-edit'),
          ),
          const SizedBox(height: 8),
          const SectionTitle('정보 및 지원'),
          _LinkTile(
            icon: Icons.privacy_tip_outlined,
            label: '개인정보처리방침',
            onTap: () => _openUrl(context,
                'https://kimmanhee.github.io/futsalconnect-legal/privacy-policy.html'),
          ),
          _LinkTile(
            icon: Icons.mail_outline,
            label: '문의하기',
            onTap: () => _openUrl(
                context, 'mailto:pado9317@gmail.com?subject=Futsal%20Connect%20문의'),
          ),
          _LinkTile(
            icon: Icons.notifications_active_outlined,
            label: '알림 진단',
            onTap: () =>
                _showNotificationDiagnostics(context, ref, user?.uid),
          ),
          const SizedBox(height: 16),
          SecondaryButton(
            label: loading ? '로그아웃 중...' : '로그아웃',
            onPressed: loading
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: loading
                  ? null
                  : () => _confirmAndDeleteAccount(context, ref, needsPassword),
              child: const Text(
                '회원 탈퇴',
                style: TextStyle(color: AppColors.error, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 회원 탈퇴 확인 → 계정·데이터 삭제. 이메일 사용자는 비밀번호 재확인을 받는다.
/// 성공 시 라우터가 로그인 화면으로 보낸다.
Future<void> _confirmAndDeleteAccount(
    BuildContext context, WidgetRef ref, bool needsPassword) async {
  final pwController = TextEditingController();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('회원 탈퇴'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('계정과 프로필 정보가 영구 삭제되며 되돌릴 수 없습니다.\n계속하시겠어요?'),
          if (needsPassword) ...[
            const SizedBox(height: 12),
            TextField(
              controller: pwController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: '비밀번호 확인',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('취소'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('탈퇴', style: TextStyle(color: AppColors.error)),
        ),
      ],
    ),
  );

  if (confirmed != true) {
    pwController.dispose();
    return;
  }

  // 라우트가 바뀌어도 살아있는 앱 레벨 메신저를 미리 확보한다.
  final messenger = ScaffoldMessenger.of(context);
  final password = needsPassword ? pwController.text : null;
  pwController.dispose();

  await ref.read(authControllerProvider.notifier).deleteAccount(password: password);
  final state = ref.read(authControllerProvider);
  if (state.hasError) {
    messenger.showSnackBar(
      SnackBar(content: Text('탈퇴 실패: ${authErrorDetail(state.error!)}')),
    );
  }
  // 성공 시엔 authStateChanges → 라우터가 로그인 화면으로 이동시킨다.
}

/// 외부 URL(개인정보처리방침·mailto 등)을 기본 앱으로 연다.
Future<void> _openUrl(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!ok) {
      messenger
          .showSnackBar(const SnackBar(content: Text('링크를 열 수 없습니다.')));
    }
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('링크를 열 수 없습니다.')));
  }
}

/// 알림 진단: 권한/APNs/FCM 토큰 상태를 조회해 다이얼로그로 보여준다.
/// (iOS에서 알림이 안 올 때 어디서 막히는지 기기에서 직접 확인하기 위함)
Future<void> _showNotificationDiagnostics(
    BuildContext context, WidgetRef ref, String? uid) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
      const SnackBar(content: Text('알림 진단 중… (몇 초 소요)')));
  Map<String, String> info;
  try {
    info = await ref.read(fcmServiceProvider).diagnostics(uid: uid);
  } catch (e) {
    info = {'오류': '$e'};
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('알림 진단'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final e in info.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• ${e.key}: ${e.value}'),
              ),
            const SizedBox(height: 8),
            const Text(
              'APNs 토큰이 "없음"이면 애플 푸시 등록 자체가 실패한 것입니다.\n'
              'FCM 토큰이 "있음"이면 이 기기 토큰이 등록됩니다.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('닫기')),
      ],
    ),
  );
}

/// 아이콘 + 라벨 + 화살표의 링크 행(정보/지원 항목).
class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 20, color: palette.textSecondary),
            const SizedBox(width: 12),
            Text(label,
                style: TextStyle(fontSize: 14, color: palette.textPrimary)),
            const Spacer(),
            Icon(Icons.chevron_right, size: 20, color: palette.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// 탭하면 갤러리에서 사진을 골라 프로필 사진을 업로드하는 아바타.
class _ProfileAvatar extends ConsumerStatefulWidget {
  const _ProfileAvatar({
    required this.uid,
    required this.initials,
    required this.photoUrl,
  });

  final String? uid;
  final String initials;
  final String? photoUrl;

  @override
  ConsumerState<_ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends ConsumerState<_ProfileAvatar> {
  bool _uploading = false;

  Future<void> _pickAndUpload() async {
    final uid = widget.uid;
    if (uid == null || _uploading) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      setState(() => _uploading = true);
      final bytes = await picked.readAsBytes();
      final url =
          await ref.read(storageRepositoryProvider).uploadProfileImage(uid, bytes);
      await ref.read(userRepositoryProvider).updatePhotoUrl(uid, url);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('프로필 사진을 변경했어요.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('사진 업로드 실패: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _pickAndUpload,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AppAvatar(
            label: widget.initials,
            size: 80,
            imageUrl: widget.photoUrl,
          ),
          if (_uploading)
            const SizedBox(
              width: 80,
              height: 80,
              child: CircleAvatar(
                backgroundColor: Colors.black45,
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                ),
              ),
            )
          else
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.camera_alt,
                    size: 16, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}

/// 개인 기록용 소형 통계 타일.
class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: palette.bgSecondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent)),
          const SizedBox(height: 4),
          Text(label,
              style: TextStyle(fontSize: 12, color: palette.textSecondary)),
        ],
      ),
    );
  }
}

