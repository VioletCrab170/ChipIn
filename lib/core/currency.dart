/// Currency metadata and money formatting.
///
/// Amounts in ChipIn are always whole units (int). No fractions: table games
/// with physical money never deal in cents.
class CurrencyInfo {
  const CurrencyInfo({
    required this.code,
    required this.symbol,
    required this.name,
    required this.flag,
    required this.notes,
    this.indianGrouping = false,
    this.symbolAfter = false,
  });

  final String code;
  final String symbol;
  final String name;
  final String flag;

  /// Banknote denominations, ascending. Used for the "cash" money style.
  final List<int> notes;

  /// Lakh/crore grouping (12,34,567) as used in BD, IN, PK, NP.
  final bool indianGrouping;
  final bool symbolAfter;
}

class Currencies {
  static const List<CurrencyInfo> all = [
    CurrencyInfo(
      code: 'BDT',
      symbol: '৳',
      name: 'Bangladeshi Taka',
      flag: '🇧🇩',
      notes: [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000],
      indianGrouping: true,
    ),
    CurrencyInfo(
      code: 'USD',
      symbol: r'$',
      name: 'US Dollar',
      flag: '🇺🇸',
      notes: [1, 2, 5, 10, 20, 50, 100],
    ),
    CurrencyInfo(
      code: 'INR',
      symbol: '₹',
      name: 'Indian Rupee',
      flag: '🇮🇳',
      notes: [1, 2, 5, 10, 20, 50, 100, 200, 500],
      indianGrouping: true,
    ),
    CurrencyInfo(
      code: 'EUR',
      symbol: '€',
      name: 'Euro',
      flag: '🇪🇺',
      notes: [1, 2, 5, 10, 20, 50, 100, 200],
    ),
    CurrencyInfo(
      code: 'GBP',
      symbol: '£',
      name: 'British Pound',
      flag: '🇬🇧',
      notes: [1, 2, 5, 10, 20, 50],
    ),
    CurrencyInfo(
      code: 'PKR',
      symbol: '₨',
      name: 'Pakistani Rupee',
      flag: '🇵🇰',
      notes: [1, 5, 10, 20, 50, 100, 500, 1000, 5000],
      indianGrouping: true,
    ),
    CurrencyInfo(
      code: 'NPR',
      symbol: 'रू',
      name: 'Nepalese Rupee',
      flag: '🇳🇵',
      notes: [1, 5, 10, 20, 50, 100, 500, 1000],
      indianGrouping: true,
    ),
    CurrencyInfo(
      code: 'AED',
      symbol: 'AED',
      name: 'UAE Dirham',
      flag: '🇦🇪',
      notes: [1, 5, 10, 20, 50, 100, 200, 500, 1000],
      symbolAfter: true,
    ),
    CurrencyInfo(
      code: 'SAR',
      symbol: 'SAR',
      name: 'Saudi Riyal',
      flag: '🇸🇦',
      notes: [1, 5, 10, 50, 100, 500],
      symbolAfter: true,
    ),
    CurrencyInfo(
      code: 'JPY',
      symbol: '¥',
      name: 'Japanese Yen',
      flag: '🇯🇵',
      notes: [1, 5, 10, 50, 100, 500, 1000, 5000, 10000],
    ),
    CurrencyInfo(
      code: 'CAD',
      symbol: r'C$',
      name: 'Canadian Dollar',
      flag: '🇨🇦',
      notes: [1, 2, 5, 10, 20, 50, 100],
    ),
    CurrencyInfo(
      code: 'AUD',
      symbol: r'A$',
      name: 'Australian Dollar',
      flag: '🇦🇺',
      notes: [1, 2, 5, 10, 20, 50, 100],
    ),
  ];

  static CurrencyInfo byCode(String code) =>
      all.firstWhere((c) => c.code == code, orElse: () => all.first);
}

/// Standard casino chip denominations, ascending.
const List<int> kChipDenominations = [
  1, 5, 10, 25, 50, 100, 500, 1000, 5000, 10000, 50000, 100000,
];

String groupDigits(int value, {bool indian = false}) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final buf = StringBuffer();
  if (!indian || digits.length <= 3) {
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
  } else {
    final head = digits.substring(0, digits.length - 3);
    final tail = digits.substring(digits.length - 3);
    for (var i = 0; i < head.length; i++) {
      if (i > 0 && (head.length - i) % 2 == 0) buf.write(',');
      buf.write(head[i]);
    }
    buf.write(',');
    buf.write(tail);
  }
  return '${negative ? '-' : ''}$buf';
}

String formatMoney(int value, CurrencyInfo c, {bool signed = false}) {
  final sign = value < 0 ? '−' : (signed && value > 0 ? '+' : '');
  final n = groupDigits(value.abs(), indian: c.indianGrouping);
  return c.symbolAfter ? '$sign$n ${c.symbol}' : '$sign${c.symbol}$n';
}

/// Short label for chips and notes: 1, 25, 1K, 5K, 100K, 1M.
String compactValue(int v) {
  if (v >= 1000000 && v % 1000000 == 0) return '${v ~/ 1000000}M';
  if (v >= 1000 && v % 1000 == 0) return '${v ~/ 1000}K';
  return '$v';
}

/// Greedy breakdown of [amount] into the given ascending [denoms].
/// Returns denomination -> count, largest first.
Map<int, int> breakdown(int amount, List<int> denoms) {
  final result = <int, int>{};
  var rest = amount;
  for (final d in denoms.reversed) {
    if (rest <= 0) break;
    final n = rest ~/ d;
    if (n > 0) {
      result[d] = n;
      rest -= n * d;
    }
  }
  return result;
}
