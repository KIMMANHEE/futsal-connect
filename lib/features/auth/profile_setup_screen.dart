import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../models/models.dart';

/// 프로필 설정(회원가입) 화면 (프로토타입 `profile-setup-screen`).
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  Foot _foot = Foot.right;
  Position _position = Position.defender;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).palette;
    return Scaffold(
      appBar: const GradientAppBar(title: '프로필 설정'),
      body: ListView(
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
                Text('사진 추가',
                    style:
                        TextStyle(fontSize: 12, color: palette.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const AppTextField(label: '이름', hint: '홍길동', initialValue: '김축구'),
          const AppTextField(
            label: '나이',
            hint: '27',
            initialValue: '27',
            keyboardType: TextInputType.number,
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
          const Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: '키 (cm)',
                  hint: '180',
                  initialValue: '178',
                  keyboardType: TextInputType.number,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: '몸무게 (kg)',
                  hint: '75',
                  initialValue: '72',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: '완료', onPressed: () => context.go('/main')),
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
