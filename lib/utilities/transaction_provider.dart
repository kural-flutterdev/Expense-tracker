import 'dart:async';
import 'package:expense_trace/models/payment_type.dart';
import 'package:expense_trace/models/transaction_type.dart';
import 'package:expense_trace/services/hive_service.dart';
import 'package:expense_trace/utilities/app_colors.dart';
import 'package:expense_trace/utilities/currency_formatter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/transaction.dart';
import '../services/firestore_service.dart';

class TransactionProvider extends ChangeNotifier {
  final _firestoreService = FirestoreService();
  final _hiveService = HiveService();

  List<Transaction> _transactions = [];
  PaymentType _paymentType = PaymentType.upi;
  double _monthlyBudget = 60000.0;
  String _currencyCode = CurrencyFormatter.defaultCurrencyCode;
  bool _aiAutoCategorize = true;
  List<Transaction> _backupTransactions = [];

  StreamSubscription<List<Transaction>>? _transactionSubscription;
  StreamSubscription<User?>? _authSubscription;

  PaymentType get paymentType => _paymentType;
  List<Transaction> get transactions => _transactions;
  double get monthlyBudget => _monthlyBudget;
  CurrencyInfo get currency => CurrencyFormatter.getByCode(_currencyCode);
  String get currencyCode => currency.code;
  String get currencySymbol => currency.symbol;
  bool get isAiAutoCategorizeEnabled => _aiAutoCategorize;

  double get budgetUsedRatio =>
      _monthlyBudget > 0 ? (totalExpense / _monthlyBudget).clamp(0.0, 1.0) : 0.0;

  double get thisMonthExpense {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 1);
    return getExpensesForTimeframe(startDate: start, endDate: end)
        .fold(0.0, (s, t) => s + t.amount);
  }

  double get thisMonthBudgetRatio {
    if (_monthlyBudget <= 0) return 0.0;
    return (thisMonthExpense / _monthlyBudget).clamp(0.0, 1.0);
  }

  double get savingsRatio {
    if (totalIncome <= 0) return 0.0;
    final net = totalIncome - totalExpense;
    if (net <= 0) return 0.0;
    return (net / totalIncome).clamp(0.0, 1.0);
  }

  TransactionProvider() {
    // 1. Instantly load offline Hive cached transactions
    _initTransactions();

    // 2. Listen to authentication state changes to sync Firestore
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _startListeningToTransactions();
      } else {
        _stopListeningToTransactions();
        _loadHiveTransactions();
      }
    });
  }

  Future<void> _initTransactions() async {
    await _loadSettings();
    await _loadHiveTransactions();
  }

  Future<void> _loadSettings() async {
    try {
      bool changed = false;
      final saved = await _hiveService.getMonthlyBudget();
      if (saved != null && saved > 0) {
        _monthlyBudget = saved;
        changed = true;
      }
      final savedCurrency = await _hiveService.getCurrencyCode();
      if (savedCurrency != null) {
        _currencyCode = CurrencyFormatter.getByCode(savedCurrency).code;
        CurrencyFormatter.setCurrency(_currencyCode);
        changed = true;
      }
      final savedAiAutoCategorize = await _hiveService.getAiAutoCategorize();
      if (savedAiAutoCategorize != null) {
        _aiAutoCategorize = savedAiAutoCategorize;
        changed = true;
      }
      if (changed) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading settings: $e');
    }
  }

  Future<void> _loadHiveTransactions() async {
    try {
      final cached = await _hiveService.getTransactions();
      // Purge any legacy dummy seed transactions if present in local Hive
      final cleanList = <Transaction>[];
      for (var tx in cached) {
        if (tx.id.startsWith('seed_')) {
          await _hiveService.deleteTransaction(tx.id);
        } else {
          cleanList.add(tx);
        }
      }
      _transactions = cleanList..sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading Hive transactions: $e');
    }
  }

  void _startListeningToTransactions() {
    _transactionSubscription?.cancel();
    _transactionSubscription = _firestoreService.getTransactions().listen(
      (List<Transaction> event) {
        // Filter out any legacy dummy seeds that might have been synced previously
        final validUserTransactions =
            event.where((tx) => !tx.id.startsWith('seed_')).toList();

        if (validUserTransactions.isNotEmpty) {
          _transactions = validUserTransactions
            ..sort((a, b) => b.date.compareTo(a.date));
          for (var tx in validUserTransactions) {
            _hiveService.addTransaction(tx);
          }
          notifyListeners();
        } else {
          // If remote Firestore has no records yet for this user, keep fresh empty state.
          // Do NOT delete anything from Firestore, and do NOT insert dummy seeds.
          _transactions = [];
          notifyListeners();
        }
      },
      onError: (err) {
        debugPrint('Firestore listen error: $err');
        _loadHiveTransactions();
      },
    );
  }

  void _stopListeningToTransactions() {
    _transactionSubscription?.cancel();
    _transactionSubscription = null;
  }

  @override
  void dispose() {
    _transactionSubscription?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> setMonthlyBudget(double value) async {
    _monthlyBudget = value;
    notifyListeners();
    try {
      await _hiveService.saveMonthlyBudget(value);
    } catch (e) {
      debugPrint('Error saving settings: $e');
    }
  }

  Future<void> setCurrency(String code) async {
    final resolved = CurrencyFormatter.getByCode(code);
    _currencyCode = resolved.code;
    CurrencyFormatter.setCurrency(resolved.code);
    notifyListeners();
    try {
      await _hiveService.saveCurrencyCode(resolved.code);
    } catch (e) {
      debugPrint('Error saving currency setting: $e');
    }
  }

  Future<void> setAiAutoCategorizeEnabled(bool enabled) async {
    _aiAutoCategorize = enabled;
    notifyListeners();
    try {
      await _hiveService.saveAiAutoCategorize(enabled);
    } catch (e) {
      debugPrint('Error saving AI auto-categorize setting: $e');
    }
  }

  Future<void> addTransaction(Transaction transaction) async {
    _transactions.removeWhere((t) => t.id == transaction.id);
    _transactions.insert(0, transaction);
    _transactions.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();

    await _hiveService.addTransaction(transaction);
    try {
      await _firestoreService.addTransaction(transaction);
    } catch (e) {
      debugPrint('Firestore sync add error: $e');
    }
  }

  Future<void> deleteTransaction(String id) async {
    final idx = _transactions.indexWhere((t) => t.id == id);
    if (idx != -1) {
      final removed = _transactions.removeAt(idx);
      _backupTransactions = [removed];
      notifyListeners();
    }
    await _hiveService.deleteTransaction(id);
    try {
      await _firestoreService.deleteTransaction(id);
    } catch (e) {
      debugPrint('Firestore sync delete error: $e');
    }
  }

  Future<void> restoreTransaction(Transaction transaction) async {
    _transactions.insert(0, transaction);
    _transactions.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();

    await _hiveService.addTransaction(transaction);
    try {
      await _firestoreService.restoreTransaction(
        transaction.id,
        transaction.toMap(),
      );
    } catch (e) {
      debugPrint('Firestore sync restore error: $e');
    }
  }

  void setPaymentType(PaymentType value) {
    _paymentType = value;
    notifyListeners();
  }

  double get totalBalance {
    double balance = 0;
    for (var tx in _transactions) {
      if (tx.type == TransactionType.income) {
        balance += tx.amount;
      } else {
        balance -= tx.amount;
      }
    }
    return balance;
  }

  double get totalIncome => _transactions
      .where((tx) => tx.type == TransactionType.income)
      .fold(0, (sum, tx) => sum + tx.amount);

  double get totalExpense => _transactions
      .where((tx) => tx.type == TransactionType.expense)
      .fold(0, (sum, tx) => sum + tx.amount);

  Future<void> deleteAllTransactions() async {
    _backupTransactions = List<Transaction>.from(_transactions);
    _transactions.clear();
    notifyListeners();

    await _hiveService.clearAll();
    try {
      await _firestoreService.deleteAllTransactions();
    } catch (e) {
      debugPrint('Firestore sync deleteAll error: $e');
    }
  }

  Future<void> undoDeleteAllTransactions() async {
    if (_backupTransactions.isNotEmpty) {
      _transactions = List<Transaction>.from(_backupTransactions);
      notifyListeners();

      for (var tx in _transactions) {
        await _hiveService.addTransaction(tx);
      }
      try {
        await _firestoreService.undoDeleteAllTransactions();
      } catch (e) {
        debugPrint('Firestore sync undoDeleteAll error: $e');
      }
      _backupTransactions.clear();
    }
  }

  /// Returns expense transactions strictly filtered within [startDate, endDate)
  List<Transaction> getExpensesForTimeframe({DateTime? startDate, DateTime? endDate}) {
    return _transactions.where((tx) {
      if (tx.type != TransactionType.expense) return false;
      if (startDate != null && tx.date.isBefore(startDate)) return false;
      if (endDate != null && !tx.date.isBefore(endDate)) return false;
      return true;
    }).toList();
  }

  /// Calculates dynamic breakdown for the 5-pillar distribution chart within an optional date range
  List<Map<String, dynamic>> getCategoryBreakdown({
    DateTime? startDate,
    DateTime? endDate,
    String? timeframe,
  }) {
    if (startDate == null && endDate == null && timeframe != null) {
      final now = DateTime.now();
      if (timeframe.toLowerCase().contains('this month')) {
        startDate = DateTime(now.year, now.month, 1);
        endDate = DateTime(now.year, now.month + 1, 1);
      } else if (timeframe.toLowerCase().contains('last month')) {
        startDate = DateTime(now.year, now.month - 1, 1);
        endDate = DateTime(now.year, now.month, 1);
      } else if (timeframe.toLowerCase().contains('yearly')) {
        startDate = DateTime(now.year, 1, 1);
        endDate = DateTime(now.year + 1, 1, 1);
      }
    }

    final expenseTxns = getExpensesForTimeframe(startDate: startDate, endDate: endDate);

    double foodAmt = 0;
    int foodCount = 0;
    double shopAmt = 0;
    int shopCount = 0;
    double travelAmt = 0;
    int travelCount = 0;
    double billsAmt = 0;
    int billsCount = 0;
    double funAmt = 0;
    int funCount = 0;

    for (var tx in expenseTxns) {
      final cat = tx.categoryLabel.toLowerCase();
      if (cat == 'food') {
        foodAmt += tx.amount;
        foodCount++;
      } else if (cat == 'shopping' || cat == 'health' || cat == 'education') {
        shopAmt += tx.amount;
        shopCount++;
      } else if (cat == 'transportation') {
        travelAmt += tx.amount;
        travelCount++;
      } else if (cat == 'utilities') {
        billsAmt += tx.amount;
        billsCount++;
      } else {
        funAmt += tx.amount;
        funCount++;
      }
    }

    final sum = foodAmt + shopAmt + travelAmt + billsAmt + funAmt;
    if (sum <= 0) {
      return const [];
    }

    final effectiveSum = sum > 0 ? sum : 1.0;

    return [
      {
        'label': 'Food',
        'fullLabel': 'Food & Dining',
        'emoji': '🍔',
        'amount': foodAmt,
        'percentage': (foodAmt / effectiveSum).clamp(0.0, 1.0),
        'color': AppColor.primary,
        'impact': '$foodCount ${foodCount == 1 ? 'Transaction' : 'Transactions'}',
        'subtext': '${((foodAmt / effectiveSum) * 100).toStringAsFixed(0)}% of total outflow',
        'count': foodCount,
      },
      {
        'label': 'Shop',
        'fullLabel': 'Shopping & Retail',
        'emoji': '🛍️',
        'amount': shopAmt,
        'percentage': (shopAmt / effectiveSum).clamp(0.0, 1.0),
        'color': AppColor.secondary,
        'impact': '$shopCount ${shopCount == 1 ? 'Transaction' : 'Transactions'}',
        'subtext': '${((shopAmt / effectiveSum) * 100).toStringAsFixed(0)}% of total outflow',
        'count': shopCount,
      },
      {
        'label': 'Travel',
        'fullLabel': 'Transportation',
        'emoji': '🚗',
        'amount': travelAmt,
        'percentage': (travelAmt / effectiveSum).clamp(0.0, 1.0),
        'color': AppColor.primaryContainer,
        'impact': '$travelCount ${travelCount == 1 ? 'Commute' : 'Commutes'}',
        'subtext': '${((travelAmt / effectiveSum) * 100).toStringAsFixed(0)}% of total outflow',
        'count': travelCount,
      },
      {
        'label': 'Bills',
        'fullLabel': 'Utilities & Subscriptions',
        'emoji': '⚡',
        'amount': billsAmt,
        'percentage': (billsAmt / effectiveSum).clamp(0.0, 1.0),
        'color': AppColor.secondaryFixed,
        'impact': '$billsCount ${billsCount == 1 ? 'Recurring' : 'Recurring'}',
        'subtext': '${((billsAmt / effectiveSum) * 100).toStringAsFixed(0)}% of total outflow',
        'count': billsCount,
      },
      {
        'label': 'Fun',
        'fullLabel': 'Entertainment & Leisure',
        'emoji': '🎟️',
        'amount': funAmt,
        'percentage': (funAmt / effectiveSum).clamp(0.0, 1.0),
        'color': AppColor.tertiary,
        'impact': '$funCount ${funCount == 1 ? 'Activity' : 'Activities'}',
        'subtext': '${((funAmt / effectiveSum) * 100).toStringAsFixed(0)}% of total outflow',
        'count': funCount,
      },
    ];
  }
}
