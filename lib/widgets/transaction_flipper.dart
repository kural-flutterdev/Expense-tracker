import 'package:flutter/material.dart';
import 'package:animated_flip_counter/animated_flip_counter.dart';
import 'package:provider/provider.dart';
import '../utilities/currency_formatter.dart';
import '../utilities/transaction_provider.dart';

class TransactionFlipper extends StatelessWidget {
  final double? value;

  const TransactionFlipper({super.key, this.value});

  @override
  Widget build(BuildContext context) {
    final resolvedValue = value ?? _tryReadProviderBalance(context);
    final theme = Theme.of(context);

    return AnimatedFlipCounter(
      value: resolvedValue,
      fractionDigits: 2,
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeInOut,
      prefix: CurrencyFormatter.symbol,
      textStyle: TextStyle(
        fontSize: 40,
        fontWeight: FontWeight.bold,
        color: resolvedValue >= 0
            ? theme.colorScheme.primary
            : theme.colorScheme.error,
      ),
    );
  }

  double _tryReadProviderBalance(BuildContext context) {
    try {
      return context.watch<TransactionProvider>().totalBalance;
    } catch (_) {
      return 0.0;
    }
  }
}
