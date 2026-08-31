import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/game_day_repository.dart';
import '../../models/draft.dart';
import '../../models/game_day.dart';
import '../../models/user_profile.dart';
import '../auth/auth_providers.dart';
import '../club/club_providers.dart';
import '../team/team_providers.dart';
import '../tier/tier_badge.dart';
import '../tier/tier_providers.dart';
import 'game_day_providers.dart';

const _hands = ['✊', '✌️', '✋'];

enum _Sort { name, myTier, avgTier }

/// 이름에서 아바타용 이니셜(앞 2글자) 추출.
String _initials(String name) => name.isEmpty
    ? '?'
    : (name.length >= 2 ? name.substring(0, 2) : name);

/// 가위바위보 드래프트 화면.
///
/// 회장이 주장을 지명하고 용병을 추가한 뒤, 주장들이 매 라운드 가위바위보를 해
/// 순위대로 팀원을 1명씩 뽑는다. 모든 회원이 실시간으로 관전한다.
class DraftScreen extends ConsumerStatefulWidget {
  const DraftScreen({super.key, required this.gameDayId});

  final String gameDayId;

  @override
  ConsumerState<DraftScreen> createState() => _DraftScreenState();
}

class _DraftScreenState extends ConsumerState<DraftScreen> {
  final _rng = Random();
  final _selectedCaptains = <String>[]; // 지명 순서 유지
  final _mercController = TextEditingController();
  _Sort _sort = _Sort.name;

  @override
  void dispose() {
    _mercController.dispose();
    super.dispose();
  }

  GameDayRepository get _repo => ref.read(gameDayRepositoryProvider);

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final club = ref.watch(currentClubProvider);
    final gdAsync = ref.watch(gameDayProvider(widget.gameDayId));
    final members =
        ref.watch(clubMembersProvider).valueOrNull ?? const <UserProfile>[];
    final membersById = {for (final m in members) m.uid: m};
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    // 드래프트 셋업/시작/초기화·팀 확정 권한: 회장 또는 세션 권한자.
    final canManage = club != null && club.canManageSessions(uid);

    return Scaffold(
      appBar: const GradientAppBar(title: '팀 편성 드래프트'),
      body: gdAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('불러오기 실패: $e')),
        data: (gd) {
          if (gd == null || club == null) {
            return Center(
              child: Text('세션을 찾을 수 없어요.',
                  style: TextStyle(color: palette.textSecondary)),
            );
          }
          String memberName(String u) =>
              membersById[u]?.name.isNotEmpty == true
                  ? membersById[u]!.name
                  : '알 수 없음';
          String refName(String ref) => gd.nameOfRef(ref, memberName);
          String? photoOf(String ref) => membersById[ref]?.photoUrl;

          final draft = gd.draft;
          if (draft == null || draft.phase == DraftPhase.setup) {
            return _SetupView(
              gd: gd,
              canManage: canManage,
              memberName: memberName,
              photoOf: photoOf,
              selectedCaptains: _selectedCaptains,
              mercController: _mercController,
              onToggleCaptain: (u) => setState(() {
                if (_selectedCaptains.contains(u)) {
                  _selectedCaptains.remove(u);
                } else {
                  _selectedCaptains.add(u);
                }
              }),
              onAddMerc: () => _addMercenary(gd),
              onRemoveMerc: (id) => _removeMercenary(gd, id),
              onStart: () => _startDraft(gd),
            );
          }

          return _DraftView(
            gd: gd,
            draft: draft,
            uid: uid,
            canManage: canManage,
            refName: refName,
            photoOf: photoOf,
            sort: _sort,
            myRatings:
                ref.watch(myRatingsProvider).valueOrNull ?? const {},
            avgTiers: ref.watch(averageTiersProvider),
            onToggleSort: () => setState(() {
              _sort = _Sort.values[(_sort.index + 1) % _Sort.values.length];
            }),
            onDrawRps: () => _drawRps(gd, draft),
            onPick: (playerRef) =>
                _repo.saveDraft(gd.clubId, gd.id, draft.pick(playerRef)),
            onSkip: () => _repo.saveDraft(gd.clubId, gd.id, draft.skip()),
            onFinish: () => _finishDraft(gd),
            onReset: () => _confirmReset(gd),
          );
        },
      ),
    );
  }

  // ── 셋업 액션 ──────────────────────────────────────────────
  Future<void> _addMercenary(GameDay gd) async {
    final name = _mercController.text.trim().isEmpty
        ? '용병${String.fromCharCode(65 + gd.mercenaries.length)}'
        : _mercController.text.trim();
    final merc = Mercenary(
        id: 'merc_${DateTime.now().millisecondsSinceEpoch}', name: name);
    _mercController.clear();
    await _repo.setMercenaries(gd.clubId, gd.id, [...gd.mercenaries, merc]);
  }

  Future<void> _removeMercenary(GameDay gd, String id) async {
    await _repo.setMercenaries(gd.clubId, gd.id,
        gd.mercenaries.where((m) => m.id != id).toList());
  }

  Future<void> _startDraft(GameDay gd) async {
    final teamCount = gd.teamCount ?? gd.suggestion.teamCount;
    if (_selectedCaptains.length != teamCount) {
      _snack('주장 $teamCount명을 지명하세요 (현재 ${_selectedCaptains.length}명)');
      return;
    }
    final colors = <String, String>{};
    for (var i = 0; i < teamCount; i++) {
      colors[draftColorOrder[i].name] = _selectedCaptains[i];
    }
    final pool = <String>[
      ...gd.attendeeUids.where((u) => !_selectedCaptains.contains(u)),
      ...gd.mercenaries.map((m) => m.id),
    ];
    final draft = Draft(
      colors: colors,
      pool: pool,
      teams: {for (final c in colors.keys) c: <String>[]},
      rpsOrder: const [],
      rpsHands: const {},
      rpsNonce: 0,
      turn: 0,
      phase: DraftPhase.rps,
      round: 1,
    );
    await _repo.saveDraft(gd.clubId, gd.id, draft);
  }

  /// 팀 확정 → 세션을 경기중 상태로 바꾸고 Score(경기 진행) 탭으로 이동.
  Future<void> _finishDraft(GameDay gd) async {
    await _repo.updateStatus(gd.clubId, gd.id, GameDayStatus.playing);
    if (mounted) context.go('/scoring');
  }

  Future<void> _drawRps(GameDay gd, Draft draft) async {
    final captains = draft.colors.values.toList()..shuffle(_rng);
    final hands = {
      for (final c in draft.colors.values) c: _hands[_rng.nextInt(_hands.length)],
    };
    await _repo.saveDraft(gd.clubId, gd.id,
        draft.withRps(captains, hands, DateTime.now().millisecondsSinceEpoch));
  }

  Future<void> _confirmReset(GameDay gd) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('드래프트 초기화'),
        content: const Text('지금까지의 팀 편성을 지우고 주장 지명부터 다시 시작할까요?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('취소')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('초기화')),
        ],
      ),
    );
    if (ok == true) {
      setState(_selectedCaptains.clear);
      await _repo.clearDraft(gd.clubId, gd.id);
    }
  }

  void _snack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }
}

// ══════════════════════════════════════════════════════════════
// 셋업 뷰 (주장 지명 + 용병)
// ══════════════════════════════════════════════════════════════
class _SetupView extends StatelessWidget {
  const _SetupView({
    required this.gd,
    required this.canManage,
    required this.memberName,
    required this.photoOf,
    required this.selectedCaptains,
    required this.mercController,
    required this.onToggleCaptain,
    required this.onAddMerc,
    required this.onRemoveMerc,
    required this.onStart,
  });

  final GameDay gd;
  final bool canManage;
  final String Function(String) memberName;
  final String? Function(String) photoOf;
  final List<String> selectedCaptains;
  final TextEditingController mercController;
  final ValueChanged<String> onToggleCaptain;
  final VoidCallback onAddMerc;
  final ValueChanged<String> onRemoveMerc;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final teamCount = gd.teamCount ?? gd.suggestion.teamCount;

    if (gd.status == GameDayStatus.voting) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('먼저 세션에서 투표를 마감해 참석 인원을 확정하세요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textSecondary)),
        ),
      );
    }
    if (!canManage) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('운영자가 주장을 지명하고 드래프트를 시작하면\n여기서 실시간으로 함께 볼 수 있어요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textSecondary)),
        ),
      );
    }

    final attendees = gd.attendeeUids;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        LeftAccentContainer(
          accent: AppColors.accent,
          background: palette.bgSecondary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('참석 ${attendees.length}명 · 용병 ${gd.mercenaries.length}명 · $teamCount팀',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('주장 $teamCount명을 지명하세요 (선택 순서대로 ${_colorNames(teamCount)})',
                  style:
                      TextStyle(fontSize: 12, color: palette.textSecondary)),
            ],
          ),
        ),
        const SectionTitle('주장 지명'),
        ...attendees.map((u) {
          final idx = selectedCaptains.indexOf(u);
          final selected = idx >= 0;
          final color = selected && idx < teamCount
              ? AppColors.ofTeam(draftColorOrder[idx])
              : null;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: palette.bgSecondary,
              borderRadius: BorderRadius.circular(12),
              border: color != null ? Border.all(color: color, width: 2) : null,
            ),
            child: ListTile(
              leading: AppAvatar(
                  label: _initials(memberName(u)),
                  size: 36,
                  imageUrl: photoOf(u)),
              title: Text(memberName(u)),
              trailing: selected
                  ? Text(idx < teamCount ? '${draftColorOrder[idx].name} 주장' : '선택됨',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: color ?? palette.textSecondary))
                  : const Icon(Icons.add_circle_outline),
              onTap: () => onToggleCaptain(u),
            ),
          );
        }),
        const SectionTitle('용병 추가'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: mercController,
                decoration: const InputDecoration(
                    hintText: '용병 이름(비우면 용병A, B…)', isDense: true),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: onAddMerc, child: const Text('추가')),
          ],
        ),
        const SizedBox(height: 8),
        ...gd.mercenaries.map((m) => Container(
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: palette.bgSecondary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: ListTile(
                dense: true,
                leading: const Text('🩹', style: TextStyle(fontSize: 18)),
                title: Text(m.name),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => onRemoveMerc(m.id),
                ),
              ),
            )),
        const SizedBox(height: 16),
        PrimaryButton(
          label: '드래프트 시작 (주장 ${selectedCaptains.length}/$teamCount)',
          onPressed: selectedCaptains.length == teamCount ? onStart : null,
        ),
      ],
    );
  }

  static String _colorNames(int count) => draftColorOrder
      .take(count)
      .map((t) => t.name)
      .join(' → ');
}

// ══════════════════════════════════════════════════════════════
// 드래프트 진행 뷰 (rps / picking / done)
// ══════════════════════════════════════════════════════════════
class _DraftView extends StatelessWidget {
  const _DraftView({
    required this.gd,
    required this.draft,
    required this.uid,
    required this.canManage,
    required this.refName,
    required this.photoOf,
    required this.sort,
    required this.myRatings,
    required this.avgTiers,
    required this.onToggleSort,
    required this.onDrawRps,
    required this.onPick,
    required this.onSkip,
    required this.onFinish,
    required this.onReset,
  });

  final GameDay gd;
  final Draft draft;
  final String? uid;
  final bool canManage;
  final String Function(String) refName;
  final String? Function(String) photoOf;
  final _Sort sort;
  final Map<String, int> myRatings;
  final Map<String, double> avgTiers;
  final VoidCallback onToggleSort;
  final VoidCallback onDrawRps;
  final ValueChanged<String> onPick;
  final VoidCallback onSkip;
  final VoidCallback onFinish;
  final VoidCallback onReset;

  bool get _iAmCurrentCaptain => uid != null && draft.currentCaptain == uid;
  bool get _amCaptain => uid != null && draft.colors.values.contains(uid);

  /// 지명(픽) 권한: 오직 "현재 순번 주장 본인"만. 회장 대리 지명은 없다.
  bool get _canPick => _iAmCurrentCaptain;

  /// 가위바위보 권한: 아무 주장 또는 운영자(세션 권한자).
  bool get _canDrawRps => _amCaptain || canManage;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 팀 현황
        for (final entry in draft.colors.entries)
          _TeamPanel(
            token: TeamColorToken.values.firstWhere(
                (t) => t.name == entry.key,
                orElse: () => TeamColorToken.blue),
            captainRef: entry.value,
            memberRefs: draft.teams[entry.key] ?? const [],
            refName: refName,
            photoOf: photoOf,
            avgTiers: avgTiers,
          ),

        const SizedBox(height: 8),

        if (draft.phase == DraftPhase.done)
          _DoneSection(
              canManage: canManage, onFinish: onFinish, onReset: onReset)
        else if (draft.phase == DraftPhase.rps)
          _RpsSection(
            round: draft.round,
            canAct: _canDrawRps,
            onDrawRps: onDrawRps,
          )
        else // picking
          _PickingSection(
            draft: draft,
            palette: palette,
            refName: refName,
            photoOf: photoOf,
            canAct: _canPick,
            iAmCurrent: _iAmCurrentCaptain,
            sort: sort,
            myRatings: myRatings,
            avgTiers: avgTiers,
            onToggleSort: onToggleSort,
            onPick: onPick,
            onSkip: onSkip,
          ),

        if (canManage && draft.phase != DraftPhase.done) ...[
          const SizedBox(height: 16),
          SecondaryButton(label: '드래프트 초기화', onPressed: onReset),
        ],
      ],
    );
  }
}

class _TeamPanel extends StatelessWidget {
  const _TeamPanel({
    required this.token,
    required this.captainRef,
    required this.memberRefs,
    required this.refName,
    required this.photoOf,
    required this.avgTiers,
  });

  final TeamColorToken token;
  final String captainRef;
  final List<String> memberRefs;
  final String Function(String) refName;
  final String? Function(String) photoOf;
  final Map<String, double> avgTiers;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final color = AppColors.ofTeam(token);
    return LeftAccentContainer(
      accent: color,
      background: palette.bgSecondary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('${token.name} 팀',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: color)),
              const Spacer(),
              Text('${memberRefs.length + 1}명',
                  style:
                      TextStyle(fontSize: 12, color: palette.textSecondary)),
            ],
          ),
          const SizedBox(height: 8),
          // 주장(전체 폭, 강조).
          _personCell(context, captainRef, isCaptain: true),
          // 팀원(2열).
          for (var i = 0; i < memberRefs.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _personCell(context, memberRefs[i])),
                  const SizedBox(width: 12),
                  Expanded(
                    child: i + 1 < memberRefs.length
                        ? _personCell(context, memberRefs[i + 1])
                        : const SizedBox(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// 한 사람 셀: 프로필 사진 + 이름 + 평균등급.
  Widget _personCell(BuildContext context, String ref,
      {bool isCaptain = false}) {
    final palette = Theme.of(context).palette;
    final name = refName(ref);
    final avg = avgTiers[ref];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AppAvatar(label: _initials(name), size: 32, imageUrl: photoOf(ref)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isCaptain ? '👑 $name' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontWeight:
                          isCaptain ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13)),
              const SizedBox(height: 2),
              avg != null
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: TierBadge(level: avg.round()),
                    )
                  : Text('미평가',
                      style: TextStyle(
                          fontSize: 11, color: palette.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }
}

class _RpsSection extends StatelessWidget {
  const _RpsSection({
    required this.round,
    required this.canAct,
    required this.onDrawRps,
  });

  final int round;
  final bool canAct;
  final VoidCallback onDrawRps;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Column(
      children: [
        const SectionTitle('가위바위보'),
        Text('$round라운드 · 주장들이 가위바위보로 지명 순서를 정해요',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: palette.textSecondary)),
        const SizedBox(height: 12),
        if (canAct)
          PrimaryButton(label: '가위바위보!', onPressed: onDrawRps)
        else
          Text('주장 또는 회장이 가위바위보를 누르길 기다리는 중…',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: palette.textSecondary)),
      ],
    );
  }
}

class _PickingSection extends StatelessWidget {
  const _PickingSection({
    required this.draft,
    required this.palette,
    required this.refName,
    required this.photoOf,
    required this.canAct,
    required this.iAmCurrent,
    required this.sort,
    required this.myRatings,
    required this.avgTiers,
    required this.onToggleSort,
    required this.onPick,
    required this.onSkip,
  });

  final Draft draft;
  final AppPalette palette;
  final String Function(String) refName;
  final String? Function(String) photoOf;
  final bool canAct;
  final bool iAmCurrent;
  final _Sort sort;
  final Map<String, int> myRatings;
  final Map<String, double> avgTiers;
  final VoidCallback onToggleSort;
  final ValueChanged<String> onPick;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final cap = draft.currentCaptain;
    final capColor = cap == null
        ? AppColors.accent
        : AppColors.ofTeam(draft.colorTokenOfCaptain(cap) ?? TeamColorToken.blue);

    // 이번 라운드 가위바위보 순위 표시
    final ranking = [
      for (var i = 0; i < draft.rpsOrder.length; i++)
        '${_medals(i)} ${refName(draft.rpsOrder[i])}'
                '${draft.rpsHands[draft.rpsOrder[i]] ?? ''}'
    ].join('   ');

    final pool = _sortedPool();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('지명 순서'),
        if (ranking.isNotEmpty)
          Text(ranking,
              style: TextStyle(fontSize: 13, color: palette.textSecondary)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            // 버전 호환을 위해 withOpacity 사용(모든 Flutter에서 동작).
            color: capColor.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: capColor),
          ),
          child: Text(
            cap == null
                ? '순서 계산 중…'
                : (iAmCurrent
                    ? '내 차례! 팀원을 뽑으세요'
                    : '${refName(cap)} 주장이 뽑는 중…'),
            style: TextStyle(fontWeight: FontWeight.w700, color: capColor),
          ),
        ),
        Row(
          children: [
            const SectionTitle('남은 인원'),
            const Spacer(),
            TextButton.icon(
              onPressed: onToggleSort,
              icon: const Icon(Icons.sort, size: 16),
              label: Text(_sortLabel(sort), style: const TextStyle(fontSize: 12)),
            ),
          ],
        ),
        if (pool.isEmpty)
          Text('남은 인원이 없어요.',
              style: TextStyle(color: palette.textSecondary)),
        for (final ref in pool)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              color: palette.bgSecondary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: ListTile(
              leading: AppAvatar(
                  label: _initials(refName(ref)),
                  size: 38,
                  imageUrl: photoOf(ref)),
              title: Text(refName(ref)),
              subtitle: _tierSubtitle(ref),
              trailing: canAct
                  ? FilledButton(
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (dctx) => AlertDialog(
                            title: const Text('팀원 지명'),
                            content: Text('${refName(ref)} 인원을 뽑는 게 맞나요?'),
                            actions: [
                              TextButton(
                                  onPressed: () =>
                                      Navigator.of(dctx).pop(false),
                                  child: const Text('아니요')),
                              FilledButton(
                                  onPressed: () =>
                                      Navigator.of(dctx).pop(true),
                                  child: const Text('네')),
                            ],
                          ),
                        );
                        if (ok == true) onPick(ref);
                      },
                      child: const Text('지명'),
                    )
                  : null,
            ),
          ),
        if (canAct) ...[
          const SizedBox(height: 8),
          SecondaryButton(
            label: iAmCurrent ? '스킵 (우리 팀 마감)' : '이 순번 스킵',
            onPressed: onSkip,
          ),
        ],
      ],
    );
  }

  Widget? _tierSubtitle(String ref) {
    final mine = myRatings[ref];
    final avg = avgTiers[ref];
    if (mine == null && avg == null) return null;
    final parts = <String>[
      if (avg != null) '평균 ${avg.toStringAsFixed(1)}',
      if (mine != null) '내 평가 $mine',
    ];
    return Text(parts.join(' · '), style: const TextStyle(fontSize: 11));
  }

  List<String> _sortedPool() {
    final pool = [...draft.pool];
    switch (sort) {
      case _Sort.name:
        pool.sort((a, b) => refName(a).compareTo(refName(b)));
        break;
      case _Sort.myTier:
        pool.sort((a, b) =>
            (myRatings[b] ?? -1).compareTo(myRatings[a] ?? -1));
        break;
      case _Sort.avgTier:
        pool.sort((a, b) =>
            (avgTiers[b] ?? -1).compareTo(avgTiers[a] ?? -1));
        break;
    }
    return pool;
  }

  static String _medals(int i) =>
      i < _medalList.length ? _medalList[i] : '${i + 1}.';
  static const _medalList = ['🥇', '🥈', '🥉'];

  static String _sortLabel(_Sort s) {
    switch (s) {
      case _Sort.name:
        return '이름순';
      case _Sort.myTier:
        return '개인 선호도';
      case _Sort.avgTier:
        return '일반 등급';
    }
  }
}

class _DoneSection extends StatelessWidget {
  const _DoneSection({
    required this.canManage,
    required this.onFinish,
    required this.onReset,
  });

  final bool canManage;
  final VoidCallback onFinish;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Column(
      children: [
        const SectionTitle('팀 편성 완료 🎉'),
        Text('모든 인원 배정이 끝났어요.',
            style: TextStyle(fontSize: 13, color: palette.textSecondary)),
        const SizedBox(height: 12),
        if (canManage) ...[
          PrimaryButton(label: '팀 확정 · 경기 시작', onPressed: onFinish),
          const SizedBox(height: 8),
          SecondaryButton(label: '드래프트 다시', onPressed: onReset),
        ] else
          Text('운영자가 팀을 확정하면 경기로 넘어가요.',
              style: TextStyle(fontSize: 12, color: palette.textSecondary)),
      ],
    );
  }
}
