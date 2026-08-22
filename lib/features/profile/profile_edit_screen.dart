import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/user_repository.dart';
import '../../models/models.dart';
import '../../models/user_profile.dart';
import '../auth/auth_providers.dart';

/// 프로필 입력 화면의 용도.
/// - [complete]: 소셜 최초 로그인 후 필수 프로필 입력(라우터 게이트가 강제).
/// - [edit]: 프로필 탭에서 기존 프로필 수정.
enum ProfileFormMode { complete, edit }

/// 개인 프로필 입력/수정 화면.
///
/// 이름/나이/주발/포지션/키/몸무게를 다룬다(이메일·비밀번호 없음). 두 용도를
/// 겸하며, [ProfileFormMode.edit]에서는 기존 값으로 폼을 채우고 저장 후 뒤로
/// 가고, [ProfileFormMode.complete]에서는 저장 시 프로필 문서가 생겨 라우터
/// 게이트가 메인으로 보낸다.
class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key, required this.mode});

  final ProfileFormMode mode;

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  Foot _foot = Foot.right;
  Position _position = Position.defender;
  bool _saving = false;
  bool _initialized = false;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  /// 폼 초기값을 한 번만 채운다. 수정 모드는 기존 프로필 값을, 완성 모드는
  /// 로그인 계정의 표시 이름(Apple/Google이 제공)을 이름 기본값으로 쓴다.
  void _maybeInit(UserProfile? profile) {
    if (_initialized) return;
    // 수정 모드에서 프로필이 아직 로딩 중이면 초기화를 미룬다.
    if (widget.mode == ProfileFormMode.edit && profile == null) return;
    _initialized = true;

    final user = ref.read(authStateProvider).valueOrNull;
    _name.text = (profile?.name.trim().isNotEmpty ?? false)
        ? profile!.name.trim()
        : (user?.displayName?.trim() ?? '');
    if (profile != null) {
      _age.text = profile.age?.toString() ?? '';
      _height.text = profile.heightCm?.toString() ?? '';
      _weight.text = profile.weightKg?.toString() ?? '';
      _foot = profile.foot;
      _position = profile.position;
    }
  }

  /// 선택 입력(숫자) 검증: 비어 있으면 통과, 있으면 양의 정수여야 한다.
  String? _optionalNumber(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final n = int.tryParse(s);
    if (n == null || n <= 0) return '숫자로 입력해주세요.';
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    setState(() => _saving = true);
    try {
      final existing = ref.read(currentUserProfileProvider).valueOrNull;
      final profile = UserProfile(
        uid: user.uid,
        name: _name.text.trim(),
        email: existing?.email ?? user.email ?? '',
        foot: _foot,
        position: _position,
        age: int.tryParse(_age.text.trim()),
        heightCm: int.tryParse(_height.text.trim()),
        weightKg: int.tryParse(_weight.text.trim()),
        // 사진과 가입 시각은 기존 값을 보존한다(최초 생성 시엔 null → 서버가 기록).
        photoUrl: existing?.photoUrl,
        createdAt: existing?.createdAt,
      );
      await ref.read(userRepositoryProvider).saveProfile(profile);
      if (user.displayName?.trim() != profile.name) {
        await user.updateDisplayName(profile.name);
      }
      if (!mounted) return;
      if (widget.mode == ProfileFormMode.edit) {
        context.pop();
      }
      // 완성 모드에서는 직접 이동하지 않는다. 프로필 문서가 생기면 라우터
      // 게이트가 /main으로 보낸다(여기서 먼저 이동하면 스트림 반영 전이라
      // 게이트가 다시 완성 화면으로 되돌릴 수 있다). _saving을 유지해 그 짧은
      // 사이 버튼이 다시 활성화되지 않게 한다.
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('저장 실패: $e')));
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final isComplete = widget.mode == ProfileFormMode.complete;
    final profileAsync = ref.watch(currentUserProfileProvider);

    // 프로필을 아직 못 읽었으면(수정 모드 새로고침 등) 로딩 표시.
    if (profileAsync.isLoading && !profileAsync.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    _maybeInit(profileAsync.valueOrNull);

    return Scaffold(
      appBar: GradientAppBar(
        title: isComplete ? '프로필 입력' : '프로필 수정',
        // 완성 모드는 필수 입력이라 뒤로가기를 막는다. 대신 잘못된 계정으로
        // 들어온 경우를 위해 로그아웃만 허용한다.
        leading: isComplete ? const SizedBox.shrink() : null,
        actions: [
          if (isComplete)
            TextButton(
              onPressed: _saving
                  ? null
                  : () => ref.read(authControllerProvider.notifier).signOut(),
              child: const Text('로그아웃',
                  style: TextStyle(color: Colors.white, fontSize: 13)),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (isComplete) ...[
              Text('시작하기 전에 프로필을 완성해주세요.',
                  style: TextStyle(fontSize: 14, color: palette.textSecondary)),
              const SizedBox(height: 16),
            ],
            _Field(
              label: '이름',
              controller: _name,
              hint: '홍길동',
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? '이름을 입력해주세요.' : null,
            ),
            _Field(
              label: '나이 (선택)',
              controller: _age,
              hint: '27',
              keyboardType: TextInputType.number,
              validator: _optionalNumber,
            ),
            _Dropdown<Foot>(
              label: '주발',
              value: _foot,
              items: Foot.values,
              labelOf: (f) => f.label,
              onChanged: (v) => setState(() => _foot = v!),
            ),
            _Dropdown<Position>(
              label: '포지션',
              value: _position,
              items: Position.values,
              labelOf: (p) => p.label,
              onChanged: (v) => setState(() => _position = v!),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Field(
                    label: '키 (선택, cm)',
                    controller: _height,
                    hint: '178',
                    keyboardType: TextInputType.number,
                    validator: _optionalNumber,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Field(
                    label: '몸무게 (선택, kg)',
                    controller: _weight,
                    hint: '72',
                    keyboardType: TextInputType.number,
                    validator: _optionalNumber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: _saving
                  ? '저장 중...'
                  : (isComplete ? '시작하기' : '저장'),
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// 라벨 + 검증이 있는 입력 필드.
class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.validator,
    this.hint,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final String? hint;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary)),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            validator: validator,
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

/// 라벨 + 선택 드롭다운.
class _Dropdown<T> extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: palette.bgPrimary,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: palette.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: value,
                isExpanded: true,
                items: items
                    .map((e) =>
                        DropdownMenuItem<T>(value: e, child: Text(labelOf(e))))
                    .toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
