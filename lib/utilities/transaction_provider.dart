import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart' show Source;
import 'package:expense_trace/models/payment_type.dart';
import 'package:expense_trace/models/transaction_type.dart';
import 'package:expense_trace/services/hive_service.dart';
import 'package:expense_trace/utilities/app_colors.dart';
import 'package:expense_trace/utilities/currency_formatter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/transaction.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

class MonthlyPulseData {
  final DateTime currentMonth;
  final DateTime previousMonth;
  final double thisMonthSpent;
  final double lastMonthSpent;
  final int thisMonthCount;
  final int lastMonthCount;
  final double dailyAverage;
  final int elapsedDays;
  final double? changePercent;
  final String? topCategory;
  final double topCategoryAmount;
  final int topCategorySharePercent;

  const MonthlyPulseData({
    required this.currentMonth,
    required this.previousMonth,
    required this.thisMonthSpent,
    required this.lastMonthSpent,
    required this.thisMonthCount,
    required this.lastMonthCount,
    required this.dailyAverage,
    required this.elapsedDays,
    required this.changePercent,
    required this.topCategory,
    required this.topCategoryAmount,
    required this.topCategorySharePercent,
  });

  double get delta => thisMonthSpent - lastMonthSpent;
}

class MonthlySpendPoint {
  final DateTime month;
  final double totalSpent;
  final int transactionCount;

  const MonthlySpendPoint({
    required this.month,
    required this.totalSpent,
    required this.transactionCount,
  });
}

class MonthlySummary {
  final DateTime? month;
  final double income;
  final double expense;
  final int transactionCount;

  const MonthlySummary({
    required this.month,
    required this.income,
    required this.expense,
    required this.transactionCount,
  });

  double get netBalance => income - expense;

  double get savingsRatio {
    if (income <= 0) return 0.0;
    final net = netBalance;
    if (net <= 0) return 0.0;
    return (net / income).clamp(0.0, 1.0);
  }
}

class TransactionProvider extends ChangeNotifier {
  final _firestoreService = FirestoreService();
  final _hiveService = HiveService();

  List<Transaction> _transactions = [];
  PaymentType _paymentType = PaymentType.upi;
  double _monthlyBudget = 0.0;
  String _currencyCode = CurrencyFormatter.defaultCurrencyCode;
  bool _aiAutoCategorize = true;
  List<Transaction> _backupTransactions = [];

  bool _isSyncing = false;
  bool _hasFirestoreData = false;
  Future<void>? _inFlightFallback;
  String? _activeUid;
  Timer? _retryTimer;

  StreamSubscription<({List<Transaction> transactions, bool isFromCache})>?
      _transactionSubscription;
  StreamSubscription<User?>? _authSubscription;

  PaymentType get paymentType => _paymentType;
  List<Transaction> get transactions => _transactions;
  double get monthlyBudget => _monthlyBudget;
  bool get hasMonthlyBudget => _monthlyBudget > 0;
  bool get isSyncing => _isSyncing;
  CurrencyInfo get currency => CurrencyFormatter.getByCode(_currencyCode);
  String get currencyCode => currency.code;
  String get currencySymbol => currency.symbol;
  bool get isAiAutoCategorizeEnabled => _aiAutoCategorize;
  String? get activeUid => _activeUid;
  bool get hasFirestoreData => _hasFirestoreData;
  int get localCachedTransactionCount => _hiveService.cachedTransactionCount;

  double get budgetUsedRatio =>
      _monthlyBudget > 0 ? (totalExpense / _monthlyBudget).clamp(0.0, 1.0) : 0.0;

  double get thisMonthExpense => getExpenseForMonth(DateTime.now());

  double getExpenseForMonth(DateTime month) {
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    return getExpensesForTimeframe(startDate: start, endDate: end)
        .fold(0.0, (s, t) => s + t.amount);
  }

  double get thisMonthBudgetRatio => getBudgetRatioForMonth(DateTime.now());

  double getBudgetRatioForMonth(DateTime month) {
    if (_monthlyBudget <= 0) return 0.0;
    return (getExpenseForMonth(month) / _monthlyBudget).clamp(0.0, 1.0);
  }

  double get savingsRatio {
    if (totalIncome <= 0) return 0.0;
    final net = totalIncome - totalExpense;
    if (net <= 0) return 0.0;
    return (net / totalIncome).clamp(0.0, 1.0);
  }

  TransactionProvider() {
    _initProvider();
  }

  Future<void> _initProvider() async {
    User? currentUser;
    try {
      currentUser = FirebaseAuth.instance.currentUser;
    } catch (_) {
      // Firebase not initialized in headless unit tests
    }

    final isGuest = AuthService().isGuestSession;
    if (currentUser != null && !currentUser.isAnonymous && !isGuest) {
      _activeUid = currentUser.uid;
      await _loadHiveTransactionsIfMatchingUid(currentUser.uid);
      _startListeningToTransactions(currentUser);
    } else {
      await _loadHiveTransactions();
    }

    await _loadSettings();

    // Listen to authentication state changes to sync Firestore on login/logout
    try {
      _authSubscription =
          FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null && !user.isAnonymous && !AuthService().isGuestSession) {
          if (_activeUid != user.uid || _transactionSubscription == null) {
            _startListeningToTransactions(user);
          }
        } else {
          _handleSignedOut();
        }
      });
    } catch (e) {
      debugPrint('Firebase auth listener unavailable: $e');
    }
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

  Future<void> _loadHiveTransactionsIfMatchingUid(String uid) async {
    try {
      final cachedUid = await _hiveService.getCachedUid();
      if (cachedUid == uid && !_hasFirestoreData) {
        await _loadHiveTransactions();
      }
    } catch (e) {
      debugPrint('Error checking cached uid: $e');
    }
  }

  Future<void> _loadHiveTransactions() async {
    try {
      if (_activeUid != null && _hasFirestoreData) return;
      final cached = await _hiveService.getTransactions();
      if (_activeUid != null && _hasFirestoreData) return;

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

  Future<void> _syncHiveCache(String uid, List<Transaction> items) async {
    try {
      await _hiveService.replaceAll(items);
      await _hiveService.saveCachedUid(uid);
    } catch (e) {
      debugPrint('Error syncing Hive cache: $e');
    }
  }

  void _startListeningToTransactions(User user, {int retryCount = 0}) {
    _retryTimer?.cancel();
    _transactionSubscription?.cancel();

    final isNewUser = _activeUid != user.uid;
    _activeUid = user.uid;
    if (isNewUser) {
      _hasFirestoreData = false;
      _transactions = [];
    }
    _isSyncing = !_hasFirestoreData;
    notifyListeners();

    _transactionSubscription =
        _firestoreService.watchTransactions(uid: user.uid).listen(
      (event) {
        if (_activeUid != user.uid) return;

        // Filter out any legacy dummy seeds that might have been synced previously
        final validUserTransactions = event.transactions
            .where((tx) => !tx.id.startsWith('seed_'))
            .toList();

        if (event.isFromCache && validUserTransactions.isEmpty) {
          // Local Firestore cache may be unhydrated right after login;
          // fetch directly from server instead of showing an empty state prematurely.
          _fetchFromServerFallback(user);
          return;
        }

        _hasFirestoreData = true;
        _isSyncing = false;
        _retryTimer?.cancel();
        _transactions = validUserTransactions
          ..sort((a, b) => b.date.compareTo(a.date));
        notifyListeners();
        _syncHiveCache(user.uid, _transactions);
      },
      onError: (err) {
        debugPrint('Firestore listen error: $err');
        _fetchFromServerFallback(user, refreshToken: true);
        if (retryCount < 3 && _activeUid == user.uid) {
          _retryTimer?.cancel();
          _retryTimer = Timer(const Duration(seconds: 2), () {
            if (_activeUid == user.uid) {
              _startListeningToTransactions(user, retryCount: retryCount + 1);
            }
          });
        } else {
          _isSyncing = false;
          _loadHiveTransactionsIfMatchingUid(user.uid);
        }
      },
    );

    // Ensure immediate server sync right after login even if snapshots() stalls
    if (!_hasFirestoreData) {
      _fetchFromServerFallback(user);
    }
  }

  Future<void> _fetchFromServerFallback(
    User user, {
    bool refreshToken = false,
  }) {
    if (_inFlightFallback != null) {
      return _inFlightFallback!;
    }
    final future = _runServerFallback(user, refreshToken: refreshToken);
    _inFlightFallback = future;
    return future.whenComplete(() {
      if (identical(_inFlightFallback, future)) {
        _inFlightFallback = null;
      }
    });
  }

  Future<void> _runServerFallback(
    User user, {
    bool refreshToken = false,
  }) async {
    try {
      if (refreshToken) {
        await user.getIdToken(true);
      }
      final remote = await _firestoreService.fetchTransactionsOnce(
        uid: user.uid,
        source: Source.server,
      );
      if (_activeUid != user.uid) return;

      final valid = remote.where((tx) => !tx.id.startsWith('seed_')).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

      _hasFirestoreData = true;
      _isSyncing = false;
      _transactions = valid;
      notifyListeners();
      await _syncHiveCache(user.uid, valid);
    } catch (e) {
      debugPrint('Firestore server fallback fetch error: $e');
      try {
        final cachedRemote = await _firestoreService.fetchTransactionsOnce(
          uid: user.uid,
          source: Source.serverAndCache,
        );
        if (_activeUid == user.uid && cachedRemote.isNotEmpty) {
          final valid = cachedRemote
              .where((tx) => !tx.id.startsWith('seed_'))
              .toList()
            ..sort((a, b) => b.date.compareTo(a.date));
          _hasFirestoreData = true;
          _transactions = valid;
          await _syncHiveCache(user.uid, valid);
        }
      } catch (_) {}
      if (_activeUid == user.uid) {
        _isSyncing = false;
        notifyListeners();
      }
    }
  }

  /// Explicitly refreshes transactions after login so the dashboard reflects
  /// the authenticated user's cloud records immediately, migrating local Guest
  /// records (when cached_uid is unset) without breaching per-UID isolation.
  Future<void> syncAfterLogin(User user) async {
    if (user.isAnonymous) {
      await refreshForGuest();
      return;
    }

    try {
      final cachedUid = await _hiveService.getCachedUid();
      if (cachedUid == null) {
        final localTxns = (await _hiveService.getTransactions())
            .where((tx) => !tx.id.startsWith('seed_'))
            .toList();
        if (localTxns.isNotEmpty) {
          for (final tx in localTxns) {
            await _firestoreService
                .addTransaction(tx)
                .timeout(const Duration(milliseconds: 800), onTimeout: () {});
          }
          await _hiveService.saveCachedUid(user.uid);
        }
      }
    } catch (e) {
      debugPrint('Guest-to-cloud migration error: $e');
    }

    if (_activeUid != user.uid || _transactionSubscription == null) {
      _startListeningToTransactions(user);
    }
    if (!_hasFirestoreData) {
      await _fetchFromServerFallback(user);
    }
  }

  /// Reloads local Hive transactions when continuing in guest mode.
  Future<void> refreshForGuest() async {
    _activeUid = null;
    _hasFirestoreData = false;
    _isSyncing = false;
    _retryTimer?.cancel();
    _stopListeningToTransactions();
    await _loadHiveTransactions();
  }

  /// Clears local Hive transaction cache and cached UID without modifying cloud records.
  Future<void> clearLocalCache() async {
    await _hiveService.clearAll();
    await _hiveService.saveCachedUid(null);
    if (_activeUid == null) {
      _transactions = [];
      notifyListeners();
      return;
    }

    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {
      // Firebase not initialized in headless unit tests
    }
    if (user != null) {
      _hasFirestoreData = false;
      _isSyncing = true;
      notifyListeners();
      await _fetchFromServerFallback(user);
    } else {
      _transactions = [];
      notifyListeners();
    }
  }

  /// Forces a fresh reload from Firestore (if signed in) or Hive (if guest).
  Future<void> forceRefresh() async {
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {
      // Firebase not initialized in headless unit tests
    }
    if (user != null && !user.isAnonymous && !AuthService().isGuestSession) {
      _hasFirestoreData = false;
      _isSyncing = true;
      notifyListeners();
      await _fetchFromServerFallback(user);
    } else {
      await _loadHiveTransactions();
    }
  }

  Future<void> _handleSignedOut() async {
    final wasCloudUser = _activeUid != null;
    _activeUid = null;
    _hasFirestoreData = false;
    _isSyncing = false;
    _retryTimer?.cancel();
    _stopListeningToTransactions();
    if (wasCloudUser) {
      _transactions = [];
      notifyListeners();
    } else {
      await _loadHiveTransactions();
    }
  }

  void _stopListeningToTransactions() {
    _transactionSubscription?.cancel();
    _transactionSubscription = null;
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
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
      await _firestoreService
          .addTransaction(transaction)
          .timeout(const Duration(milliseconds: 600), onTimeout: () {});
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
      await _firestoreService
          .deleteTransaction(id)
          .timeout(const Duration(milliseconds: 600), onTimeout: () {});
    } catch (e) {
      debugPrint('Firestore sync delete error: $e');
    }
  }

  Future<void> restoreTransaction(Transaction transaction) async {
    _transactions.removeWhere((t) => t.id == transaction.id);
    _transactions.insert(0, transaction);
    _transactions.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();

    await _hiveService.addTransaction(transaction);
    try {
      await _firestoreService
          .restoreTransaction(transaction.id, transaction.toMap())
          .timeout(const Duration(milliseconds: 600), onTimeout: () {});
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
      await _firestoreService
          .deleteAllTransactions()
          .timeout(const Duration(milliseconds: 800), onTimeout: () {});
    } catch (e) {
      debugPrint('Firestore sync deleteAll error: $e');
    }
  }

  Future<void> undoDeleteAllTransactions() async {
    if (_backupTransactions.isNotEmpty) {
      _transactions = List<Transaction>.from(_backupTransactions)
        ..sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();

      for (var tx in _transactions) {
        await _hiveService.addTransaction(tx);
      }
      try {
        await _firestoreService
            .undoDeleteAllTransactions()
            .timeout(const Duration(milliseconds: 800), onTimeout: () {});
      } catch (e) {
        debugPrint('Firestore sync undoDeleteAll error: $e');
      }
      _backupTransactions.clear();
    }
  }

  /// Returns transactions strictly filtered within [startDate, endDate) and optional [type].
  List<Transaction> getTransactionsForTimeframe({
    DateTime? startDate,
    DateTime? endDate,
    TransactionType? type,
  }) {
    return _transactions.where((tx) {
      if (type != null && tx.type != type) return false;
      if (startDate != null && tx.date.isBefore(startDate)) return false;
      if (endDate != null && !tx.date.isBefore(endDate)) return false;
      return true;
    }).toList();
  }

  /// Returns all transactions belonging to the calendar month of [month].
  List<Transaction> getTransactionsForMonth(DateTime month) {
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    return getTransactionsForTimeframe(startDate: start, endDate: end);
  }

  /// Computes income, expense, net balance, and count for a list of [items].
  MonthlySummary summarizeTransactions(
    List<Transaction> items, {
    DateTime? month,
  }) {
    double income = 0.0;
    double expense = 0.0;
    for (final tx in items) {
      if (tx.type == TransactionType.income) {
        income += tx.amount;
      } else {
        expense += tx.amount;
      }
    }
    return MonthlySummary(
      month: month == null ? null : DateTime(month.year, month.month, 1),
      income: income,
      expense: expense,
      transactionCount: items.length,
    );
  }

  /// Computes income, expense, net balance, and count for [month].
  MonthlySummary getSummaryForMonth(DateTime month) {
    final normalized = DateTime(month.year, month.month, 1);
    return summarizeTransactions(
      getTransactionsForMonth(normalized),
      month: normalized,
    );
  }

  /// Returns distinct calendar months containing transactions, sorted newest first.
  List<DateTime> getAvailableMonths({
    DateTime? referenceDate,
    bool includeCurrentMonth = true,
  }) {
    final months = <DateTime>{};
    if (includeCurrentMonth) {
      final now = referenceDate ?? DateTime.now();
      months.add(DateTime(now.year, now.month, 1));
    }
    for (final tx in _transactions) {
      months.add(DateTime(tx.date.year, tx.date.month, 1));
    }
    final sorted = months.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  /// Returns expense transactions strictly filtered within [startDate, endDate)
  List<Transaction> getExpensesForTimeframe({DateTime? startDate, DateTime? endDate}) {
    return getTransactionsForTimeframe(
      startDate: startDate,
      endDate: endDate,
      type: TransactionType.expense,
    );
  }

  /// Computes Month-over-Month spending comparison metrics for [referenceDate]
  /// (defaults to `DateTime.now()`).
  MonthlyPulseData getMonthlySpendingPulse({DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();
    final currentMonthStart = DateTime(now.year, now.month, 1);
    final currentMonthEnd = DateTime(now.year, now.month + 1, 1);
    final previousMonthStart = DateTime(now.year, now.month - 1, 1);

    final thisMonthTxns = getExpensesForTimeframe(
      startDate: currentMonthStart,
      endDate: currentMonthEnd,
    );
    final lastMonthTxns = getExpensesForTimeframe(
      startDate: previousMonthStart,
      endDate: currentMonthStart,
    );

    final thisMonthSpent =
        thisMonthTxns.fold<double>(0.0, (sum, tx) => sum + tx.amount);
    final lastMonthSpent =
        lastMonthTxns.fold<double>(0.0, (sum, tx) => sum + tx.amount);

    final elapsedDays = now.day.clamp(1, 31);
    final dailyAverage = thisMonthSpent / elapsedDays;
    final double? changePercent = lastMonthSpent > 0
        ? ((thisMonthSpent - lastMonthSpent) / lastMonthSpent) * 100.0
        : null;

    final categoryTotals = <String, double>{};
    for (final tx in thisMonthTxns) {
      final rawLabel = tx.categoryLabel.trim();
      final label = rawLabel.isEmpty ? 'Others' : rawLabel;
      categoryTotals[label] = (categoryTotals[label] ?? 0.0) + tx.amount;
    }

    String? topCategory;
    double topCategoryAmount = 0.0;
    int topCategorySharePercent = 0;

    if (categoryTotals.isNotEmpty && thisMonthSpent > 0) {
      final sortedCategories = categoryTotals.entries.toList()
        ..sort((a, b) {
          final byAmount = b.value.compareTo(a.value);
          return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
        });
      final topEntry = sortedCategories.first;
      topCategory = topEntry.key;
      topCategoryAmount = topEntry.value;
      topCategorySharePercent =
          ((topCategoryAmount / thisMonthSpent) * 100).round().clamp(0, 100);
    }

    return MonthlyPulseData(
      currentMonth: currentMonthStart,
      previousMonth: previousMonthStart,
      thisMonthSpent: thisMonthSpent,
      lastMonthSpent: lastMonthSpent,
      thisMonthCount: thisMonthTxns.length,
      lastMonthCount: lastMonthTxns.length,
      dailyAverage: dailyAverage,
      elapsedDays: elapsedDays,
      changePercent: changePercent,
      topCategory: topCategory,
      topCategoryAmount: topCategoryAmount,
      topCategorySharePercent: topCategorySharePercent,
    );
  }

  /// Returns monthly expense totals for the last [monthCount] calendar months
  /// ending at [referenceDate] (defaults to `DateTime.now()`), ordered oldest to newest.
  List<MonthlySpendPoint> getMonthlySpendingHistory({
    int monthCount = 6,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final safeCount = monthCount.clamp(1, 24);
    final windowStart = DateTime(now.year, now.month - safeCount + 1, 1);
    final windowEnd = DateTime(now.year, now.month + 1, 1);

    final totals = <DateTime, double>{};
    final counts = <DateTime, int>{};

    for (final tx in _transactions) {
      if (tx.type != TransactionType.expense) continue;
      if (tx.date.isBefore(windowStart) || !tx.date.isBefore(windowEnd)) {
        continue;
      }
      final key = DateTime(tx.date.year, tx.date.month, 1);
      totals[key] = (totals[key] ?? 0.0) + tx.amount;
      counts[key] = (counts[key] ?? 0) + 1;
    }

    return List<MonthlySpendPoint>.generate(safeCount, (index) {
      final offset = safeCount - 1 - index;
      final month = DateTime(now.year, now.month - offset, 1);
      return MonthlySpendPoint(
        month: month,
        totalSpent: totals[month] ?? 0.0,
        transactionCount: counts[month] ?? 0,
      );
    });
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
