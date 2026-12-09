import 'package:intl/intl.dart';

class CurrencyInfo {
  final String code;
  final String name;
  final String symbol;
  final String region;

  const CurrencyInfo({
    required this.code,
    required this.name,
    required this.symbol,
    required this.region,
  });

  String get displaySubtitle {
    final trimmed = symbol.trim();
    final label = trimmed == code ? code : '$trimmed $code';
    return '$name ($label) / $region';
  }
}

class CurrencyFormatter {
  static const String defaultCurrencyCode = 'INR';

  static const List<CurrencyInfo> supportedCurrencies = [
    CurrencyInfo(
      code: 'INR',
      name: 'Indian Rupee',
      symbol: '₹',
      region: 'Asia-Kolkata',
    ),
    CurrencyInfo(
      code: 'USD',
      name: 'US Dollar',
      symbol: r'$',
      region: 'America-New York',
    ),
    CurrencyInfo(
      code: 'EUR',
      name: 'Euro',
      symbol: '€',
      region: 'Europe-Berlin',
    ),
    CurrencyInfo(
      code: 'GBP',
      name: 'British Pound',
      symbol: '£',
      region: 'Europe-London',
    ),
    CurrencyInfo(
      code: 'JPY',
      name: 'Japanese Yen',
      symbol: '¥',
      region: 'Asia-Tokyo',
    ),
    CurrencyInfo(
      code: 'AED',
      name: 'UAE Dirham',
      symbol: 'AED ',
      region: 'Asia-Dubai',
    ),
    CurrencyInfo(
      code: 'AUD',
      name: 'Australian Dollar',
      symbol: r'A$',
      region: 'Australia-Sydney',
    ),
    CurrencyInfo(
      code: 'CAD',
      name: 'Canadian Dollar',
      symbol: r'CA$',
      region: 'America-Toronto',
    ),
    CurrencyInfo(
      code: 'SGD',
      name: 'Singapore Dollar',
      symbol: r'S$',
      region: 'Asia-Singapore',
    ),
    CurrencyInfo(
      code: 'CHF',
      name: 'Swiss Franc',
      symbol: 'CHF ',
      region: 'Europe-Zurich',
    ),
    CurrencyInfo(
      code: 'CNY',
      name: 'Chinese Yuan',
      symbol: '¥',
      region: 'Asia-Shanghai',
    ),
    CurrencyInfo(
      code: 'SAR',
      name: 'Saudi Riyal',
      symbol: 'SAR ',
      region: 'Asia-Riyadh',
    ),
  ];

  static CurrencyInfo _currentCurrency = supportedCurrencies.first;
  static NumberFormat _currencyFormat = _buildFormat(_currentCurrency.symbol, 0);
  static NumberFormat _currencyFormatWithDecimals =
      _buildFormat(_currentCurrency.symbol, 2);

  static NumberFormat _buildFormat(String symbol, int decimalDigits) {
    return NumberFormat.currency(
      symbol: symbol,
      decimalDigits: decimalDigits,
    );
  }

  static CurrencyInfo get currentCurrency => _currentCurrency;
  static String get symbol => _currentCurrency.symbol;

  static CurrencyInfo getByCode(String code) {
    return supportedCurrencies.firstWhere(
      (c) => c.code == code,
      orElse: () => supportedCurrencies.first,
    );
  }

  static void setCurrency(String code) {
    final next = getByCode(code);
    _currentCurrency = next;
    _currencyFormat = _buildFormat(next.symbol, 0);
    _currencyFormatWithDecimals = _buildFormat(next.symbol, 2);
  }

  static String format(double amount) {
    if (amount % 1 == 0) {
      return _currencyFormat.format(amount);
    }
    return _currencyFormatWithDecimals.format(amount);
  }
}
