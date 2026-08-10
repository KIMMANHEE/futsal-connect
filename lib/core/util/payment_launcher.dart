import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// 송금 딥링크(토스) 시도 + 실패 시 계좌·금액 복사 폴백.
///
/// ⚠️ 은행/간편송금 앱 딥링크는 공식 스펙이 아니라 기기·앱 버전에 따라
/// 열리지 않을 수 있다. 열리지 않으면 계좌 정보를 클립보드에 복사한다.
class PaymentLauncher {
  const PaymentLauncher._();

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
        SnackBar(content: Text('계좌 정보를 복사했어요: $text')),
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
