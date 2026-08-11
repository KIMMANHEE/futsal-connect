import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// 송금 딥링크(토스) 시도 + 실패 시 계좌·금액 복사 폴백.
///
/// ⚠️ 은행/간편송금 앱 딥링크는 공식 스펙이 아니라 기기·앱 버전에 따라
/// 열리지 않을 수 있다. 열리지 않으면 계좌 정보를 클립보드에 복사한다.
class PaymentLauncher {
  const PaymentLauncher._();

  /// 송금 방법 선택 시트(토스 / 카카오페이 / 계좌·금액 복사)를 띄운다.
  ///
  /// 사용자가 하나라도 선택하면 true, 그냥 닫으면 false를 반환한다.
  static Future<bool> showSendSheet(
    BuildContext context, {
    required String bank,
    required String number,
    required int amount,
    String holder = '',
  }) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text('송금 방법 · ${_won(amount)}원',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Text('🟦', style: TextStyle(fontSize: 22)),
              title: const Text('토스로 송금'),
              subtitle: const Text('토스 앱에서 계좌·금액 채워 열기(가능 시)'),
              onTap: () => Navigator.of(ctx).pop('toss'),
            ),
            ListTile(
              leading: const Text('🟨', style: TextStyle(fontSize: 22)),
              title: const Text('카카오페이 열기'),
              subtitle: const Text('계좌·금액 복사 후 카카오페이 앱 열기'),
              onTap: () => Navigator.of(ctx).pop('kakao'),
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('계좌·금액 복사'),
              onTap: () => Navigator.of(ctx).pop('copy'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return false;
    switch (choice) {
      case 'toss':
        await sendViaToss(context,
            bank: bank, number: number, amount: amount, holder: holder);
        break;
      case 'kakao':
        await sendViaKakaoPay(context,
            bank: bank, number: number, amount: amount, holder: holder);
        break;
      case 'copy':
        await copyAccount(context,
            bank: bank, number: number, amount: amount, holder: holder);
        break;
    }
    return true;
  }

  /// 카카오페이로 송금을 유도한다.
  ///
  /// 카카오페이는 계좌·금액을 미리 채우는 공개 송금 스킴이 없어, 먼저 계좌·금액을
  /// 클립보드에 복사한 뒤 카카오페이(없으면 카카오톡) 앱을 best-effort로 연다.
  /// 앱이 열리지 않아도 복사는 되어 있어 계좌송금에 붙여넣을 수 있다.
  static Future<void> sendViaKakaoPay(
    BuildContext context, {
    required String bank,
    required String number,
    required int amount,
    String holder = '',
  }) async {
    await copyAccount(context,
        bank: bank,
        number: number,
        amount: amount,
        holder: holder,
        message: '계좌·금액을 복사했어요. 카카오페이 계좌송금에 붙여넣으세요.');
    // 공식 스펙이 아니므로 후보 스킴을 순서대로 시도한다.
    for (final scheme in const ['kakaopay://', 'kakaotalk://']) {
      final uri = Uri.parse(scheme);
      try {
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          return;
        }
      } catch (_) {
        // 다음 후보 시도.
      }
    }
  }

  /// 토스 송금 화면을 연다. 실패하면 [copyAccount]로 폴백.
  static Future<void> sendViaToss(
    BuildContext context, {
    required String bank,
    required String number,
    required int amount,
    String holder = '',
  }) async {
    final uri = Uri.parse(
      'supertoss://send?bank=${Uri.encodeComponent(bank)}'
      '&accountNo=${Uri.encodeComponent(number)}'
      '&amount=$amount',
    );
    var launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched =
            await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      await copyAccount(context,
          bank: bank, number: number, amount: amount, holder: holder);
    }
  }

  /// 계좌·금액을 클립보드에 복사하고 안내한다.
  static Future<void> copyAccount(
    BuildContext context, {
    required String bank,
    required String number,
    int? amount,
    String holder = '',
    String? message,
  }) async {
    final text = [
      if (bank.isNotEmpty) bank,
      number,
      if (holder.isNotEmpty) '($holder)',
      if (amount != null) '${_won(amount)}원',
    ].join(' ');
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? '계좌 정보를 복사했어요: $text')),
      );
    }
  }

  static String _won(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

/// 금액을 천단위 콤마로 포맷.
String wonFormat(int amount) => PaymentLauncher._won(amount);
