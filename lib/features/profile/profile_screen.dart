import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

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
          else ...[
            StatCard(value: '${stats.totalMatches}', label: '누적 경기'),
            Row(
              children: [
                for (final t in TeamColorToken.values) ...[
                  if (t != TeamColorToken.blue) const SizedBox(width: 12),
                  Expanded(child: _WinTile(team: t, wins: stats.winsOf(t))),
                ],
              ],
            ),
            if (stats.draws > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('무승부 ${stats.draws}회',
                    style: TextStyle(
                        fontSize: 13, color: palette.textSecondary)),
              ),
          ],
          const SizedBox(height: 24),
          if (club != null) ...[
            SecondaryButton(
              label: '회원 등급 평가',
              onPressed: () => context.push('/tiers'),
            ),
            const SizedBox(height: 8),
          ],
          const SecondaryButton(label: '프로필 수정'),
          const SizedBox(height: 8),
          SecondaryButton(
            label: loading ? '로그아웃 중...' : '로그아웃',
            onPressed: loading
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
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

/// 팀별 승수 타일.
class _WinTile extends StatelessWidget {
  const _WinTile({required this.team, required this.wins});

  final TeamColorToken team;
  final int wins;

  static const _names = {
    TeamColorToken.blue: 'Blue',
    TeamColorToken.yellow: 'Yellow',
    TeamColorToken.red: 'Red',
  };

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return LeftAccentContainer(
      accent: AppColors.ofTeam(team),
      background: palette.bgSecondary,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(
        children: [
          Text('$wins',
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ofTeam(team))),
          const SizedBox(height: 4),
          Text('${_names[team]} 승',
              style: TextStyle(fontSize: 12, color: palette.textSecondary)),
        ],
      ),
    );
  }
}
