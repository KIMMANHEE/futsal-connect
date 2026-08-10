/// 송금 받을 계좌 정보.
class Account {
  const Account({this.bank = '', this.number = '', this.holder = ''});
  final String bank;
  final String number;
  final String holder;

  bool get isEmpty => bank.isEmpty && number.isEmpty;
  bool get isNotEmpty => !isEmpty;

  Map<String, dynamic> toMap() =>
      {'bank': bank, 'number': number, 'holder': holder};

  factory Account.fromMap(Map<String, dynamic>? m) => Account(
        bank: (m?['bank'] as String?) ?? '',
        number: (m?['number'] as String?) ?? '',
        holder: (m?['holder'] as String?) ?? '',
      );
}

/// 순위별 구장비 + 받는 계좌.
class FeeSettings {
  const FeeSettings({required this.amounts, required this.account});

  /// 순위(1,2,3) -> 금액(원).
  final Map<int, int> amounts;
  final Account account;

  int amountForRank(int rank) => amounts[rank] ?? 0;

  Map<String, dynamic> toMap() => {
        'amounts': {for (final e in amounts.entries) '${e.key}': e.value},
        'account': account.toMap(),
      };

  factory FeeSettings.fromMap(Map<String, dynamic>? m) {
    final amounts = <int, int>{};
    (m?['amounts'] as Map?)?.forEach((k, v) {
      final rank = int.tryParse('$k');
      if (rank != null && v is num) amounts[rank] = v.toInt();
    });
    return FeeSettings(
      amounts: amounts,
      account: Account.fromMap(
          (m?['account'] as Map?)?.cast<String, dynamic>()),
    );
  }

  static const empty =
      FeeSettings(amounts: {}, account: Account());
}

/// 한 사람의 납부 상태.
class Payment {
  const Payment({this.paid = false, this.paidByUid});
  final bool paid;

  /// 대납한 사람의 uid(본인이 냈으면 null 또는 본인 uid).
  final String? paidByUid;

  Map<String, dynamic> toMap() =>
      {'paid': paid, if (paidByUid != null) 'paidByUid': paidByUid};

  factory Payment.fromMap(Map<String, dynamic> m) => Payment(
        paid: (m['paid'] as bool?) ?? false,
        paidByUid: m['paidByUid'] as String?,
      );
}
