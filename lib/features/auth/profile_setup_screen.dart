import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../models/models.dart';
import 'auth_providers.dart';

/// 회원가입 + 프로필 설정 화면 (프로토타입 `profile-setup-screen`).
///
/// 2단계: 이메일/비밀번호로 실제 계정을 생성한다. 이름은 표시 이름으로 저장하고,
/// 나머지 프로필 항목(나이/주발/포지션/키/몸무게)은 3단계에서 Firestore에 저장한다.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() =>
      _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  Foot _foot = Foot.right;
  Position _position = Position.defender;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  /// 선택 입력(숫자)의 검증: 비어 있으면 통과, 있으면 양의 정수여야 한다.
  String? _optionalNumber(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final n = int.tryParse(s);
    if (n == null || n <= 0) return '숫자로 입력해주세요.';
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authControllerProvider.notifier).signUp(
          email: _email.text,
          password: _password.text,
          name: _name.text,
          foot: _foot,
          position: _position,
          age: int.tryParse(_age.text.trim()),
          heightCm: int.tryParse(_height.text.trim()),
          weightKg: int.tryParse(_weight.text.trim()),
        );
    final state = ref.read(authControllerProvider);
    if (state.hasError && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authErrorMessage(state.error!))),
      );
    }
    // 성공 시 화면 전환은 라우터 리다이렉트가 처리한다.
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    final loading = ref.watch(authControllerProvider).isLoading;

    return Scaffold(
      appBar: GradientAppBar(
        title: '회원가입',
        leading: BackButton(onPressed: () => context.go('/login')),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Text('📸', style: TextStyle(fontSize: 32)),
                  ),
                  const SizedBox(height: 8),
                  Text('사진 추가 (다음 단계)',
                      style: TextStyle(
                          fontSize: 12, color: palette.textSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _Field(
              label: '이메일',
              controller: _email,
              hint: 'your@email.com',
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                final value = v?.trim() ?? '';
                if (value.isEmpty) return '이메일을 입력해주세요.';
                if (!value.contains('@') || !value.contains('.')) {
                  return '올바른 이메일 형식이 아닙니다.';
                }
                return null;
              },
            ),
            _Field(
              label: '비밀번호 (6자 이상)',
              controller: _password,
              hint: '••••••••',
              obscureText: true,
              validator: (v) {
                if ((v ?? '').length < 6) return '비밀번호는 6자 이상이어야 합니다.';
                return null;
              },
            ),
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
              label: loading ? '가입 중...' : '완료',
              onPressed: loading ? null : _submit,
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
    this.obscureText = false,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final String? hint;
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
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary)),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            obscureText: obscureText,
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
