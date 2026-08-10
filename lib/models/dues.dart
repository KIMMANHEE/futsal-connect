import 'fee.dart';

/// Firestore `clubs/{clubId}/dues/{yyyy-MM}` — 월 회비.
class MonthlyDues {
  const MonthlyDues({
    required this.month,
    required this.amount,
    required this.account,
    required this.payments,
  });

  /// 'yyyy-MM'.
  final String month;
  final int amount;
  final Account account;

  /// uid -> 납부 상태.
  final Map<String, Payment> payments;

  Map<String, dynamic> toMap() => {
        'amount': amount,
        'account': account.toMap(),
        'payments': {
          for (final e in payments.entries) e.key: e.value.toMap()
        },
      };

  factory MonthlyDues.empty(String month) => MonthlyDues(
      month: month, amount: 0, account: const Account(), payments: const {});

  factory MonthlyDues.fromDoc(String month, Map<String, dynamic> m) {
    final payments = <String, Payment>{};
    (m['payments'] as Map?)?.forEach((k, v) {
      if (k is String && v is Map) {
        payments[k] = Payment.fromMap(Map<String, dynamic>.from(v));
      }
    });
    return MonthlyDues(
      month: month,
      amount: (m['amount'] as num?)?.toInt() ?? 0,
      account: Account.fromMap((m['account'] as Map?)?.cast<String, dynamic>()),
      payments: payments,
    );
  }
}

/// 'yyyy-MM' 문자열 생성.
String monthKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';
