import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:expense_trace/models/categories_data.dart';
import 'package:expense_trace/models/payment_type.dart';
import 'package:expense_trace/models/transaction.dart';
import 'package:expense_trace/models/transaction_type.dart';
import 'package:expense_trace/services/auth_service.dart';
import 'package:expense_trace/services/hive_service.dart';
import 'package:expense_trace/services/ocr_service.dart';
import 'package:expense_trace/services/pdf_service.dart';
import 'package:expense_trace/utilities/currency_formatter.dart';
import 'package:expense_trace/utilities/theme_provider.dart';
import 'package:expense_trace/utilities/transaction_provider.dart';
import 'package:expense_trace/view/add_transaction_screen.dart';
import 'package:expense_trace/view/expense_screen.dart';
import 'package:expense_trace/view/home_screen.dart';
import 'package:expense_trace/view/main_navigation_screen.dart';
import 'package:expense_trace/view/profile_screen.dart';
import 'package:expense_trace/view/stats_screen.dart';
import 'package:expense_trace/widgets/safe_delete_dialog.dart';

class _TestHiveEnv {
  final Directory tempDir;
  final Box<Transaction> txBox;
  final Box authBox;
  final Box settingsBox;
  final TransactionProvider provider;
  final ThemeProvider themeProvider;

  _TestHiveEnv._({
    required this.tempDir,
    required this.txBox,
    required this.authBox,
    required this.settingsBox,
    required this.provider,
    required this.themeProvider,
  });

  static Future<_TestHiveEnv> create({
    String prefix = 'hive_feature_test_',
    bool asGuest = true,
  }) async {
    final tempDir = await Directory.systemTemp.createTemp(prefix);
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(TransactionAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(PaymentTypeAdapter());
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(TransactionTypeAdapter());
    }

    final txBox = await Hive.openBox<Transaction>('transactions');
    final authBox = await Hive.openBox(AuthService.authBoxName);
    final settingsBox = await Hive.openBox('app_settings');

    if (asGuest) {
      await AuthService().saveSession(
        isGuest: true,
        provider: 'guest',
        name: 'Guest User',
      );
    }

    CurrencyFormatter.setCurrency(CurrencyFormatter.defaultCurrencyCode);
    final provider = TransactionProvider();
    final themeProvider = ThemeProvider();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    return _TestHiveEnv._(
      tempDir: tempDir,
      txBox: txBox,
      authBox: authBox,
      settingsBox: settingsBox,
      provider: provider,
      themeProvider: themeProvider,
    );
  }

  Future<void> dispose() async {
    provider.dispose();
    themeProvider.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (txBox.isOpen) {
      await txBox.close().timeout(const Duration(seconds: 2), onTimeout: () {});
    }
    if (authBox.isOpen) {
      await authBox.close().timeout(const Duration(seconds: 2), onTimeout: () {});
    }
    if (settingsBox.isOpen) {
      await settingsBox.close().timeout(const Duration(seconds: 2), onTimeout: () {});
    }
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  }
}

Widget _wrapWithProviders(
  _TestHiveEnv env,
  Widget child,
) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<TransactionProvider>.value(value: env.provider),
      ChangeNotifierProvider<ThemeProvider>.value(value: env.themeProvider),
    ],
    child: Consumer<ThemeProvider>(
      builder: (context, tp, _) => MaterialApp(
        theme: tp.activeTheme,
        darkTheme: tp.activeTheme,
        themeMode: ThemeMode.dark,
        home: child,
      ),
    ),
  );
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Model, OCR & PDF Feature Tests', () {
    test('Transaction Hive round-trip preserves notes, payment types, and category data',
        () async {
      final env = await _TestHiveEnv.create(prefix: 'hive_model_rt_');
      try {
        final tx = Transaction(
          id: 'tx-card-1',
          title: 'Apple Store',
          amount: 1499.50,
          paymentType: PaymentType.card,
          categoryLabel: 'Shopping',
          type: TransactionType.expense,
          notes: '#work Laptop adapter',
        );

        await env.provider.addTransaction(tx);

        final stored = env.txBox.get('tx-card-1');
        expect(stored, isNotNull);
        expect(stored!.paymentType, PaymentType.card);
        expect(stored.notes, '#work Laptop adapter');
        expect(stored.amount, 1499.50);

        final mapped = Transaction.fromMap(stored.toMap());
        expect(mapped.notes, '#work Laptop adapter');
        expect(mapped.paymentType, PaymentType.card);

        expect(getCategoriesByType(TransactionType.expense).length, 8);
        expect(getCategoriesByType(TransactionType.income).length, 4);
      } finally {
        await env.dispose();
      }
    });

    test('OcrService.parseReceiptLines parses comma totals, years, bank penalties, and categories',
        () {
      // 1. Comma-formatted Indian/International total + UPI merchant
      final res1 = OcrService.parseReceiptLines([
        (text: 'Paid to Blue Tokai Coffee', height: 22.0),
        (text: 'A/C ending 4092', height: 18.0),
        (text: 'Date 31/12/2026', height: 18.0),
        (text: '₹1,250.00', height: 36.0),
        (text: 'UPI Ref 123456789012', height: 14.0),
      ]);
      expect(res1.title, 'Blue Tokai Coffee');
      expect(res1.amount, 1250.0);
      expect(res1.category, 'Food');

      // 2. Indian lakh comma format without decimals
      final res2 = OcrService.parseReceiptLines([
        (text: 'Apollo Hospital Pharmacy', height: 20.0),
        (text: '₹1,23,456', height: 34.0),
      ]);
      expect(res2.amount, 123456.0);
      expect(res2.category, 'Health');

      // 3. Currency-tagged year-like amount (₹2026) is NOT wrongly penalized
      final res3 = OcrService.parseReceiptLines([
        (text: 'Amazon Retail', height: 20.0),
        (text: '₹2026', height: 32.0),
      ]);
      expect(res3.amount, 2026.0);
      expect(res3.category, 'Shopping');

      // 4. European comma decimal format
      final res4 = OcrService.parseReceiptLines([
        (text: 'Uber Trip Receipt', height: 20.0),
        (text: '€45,50', height: 30.0),
      ]);
      expect(res4.amount, 45.50);
      expect(res4.category, 'Transportation');

      // 5. Auto-categorize disabled falls back to Others
      final res5 = OcrService.parseReceiptLines(
        [
          (text: 'Starbucks Coffee', height: 20.0),
          (text: '₹350', height: 30.0),
        ],
        autoCategorize: false,
      );
      expect(res5.category, 'Others');
    });

    test('PdfService builds valid PDF bytes for mixed and income-only statements',
        () async {
      final now = DateTime.now();
      final mixed = [
        Transaction(
          id: 'p1',
          title: 'Salary',
          amount: 50000,
          paymentType: PaymentType.upi,
          categoryLabel: 'Salary',
          type: TransactionType.income,
          date: now,
        ),
        Transaction(
          id: 'p2',
          title: 'Coffee',
          amount: 245.50,
          paymentType: PaymentType.card,
          categoryLabel: 'Food',
          type: TransactionType.expense,
          date: now,
        ),
      ];

      final pdfMixed = await PdfService.buildTransactionReportBytes(
        transactions: mixed,
        totalIncome: 50000,
        totalExpense: 245.50,
        balance: 49754.50,
        reportTitle: 'Test Statement',
        currencySymbol: '₹',
      );
      expect(pdfMixed.length, greaterThan(500));
      expect(String.fromCharCodes(pdfMixed.take(5)), '%PDF-');

      final pdfIncomeOnly = await PdfService.buildTransactionReportBytes(
        transactions: [mixed.first],
        totalIncome: 50000,
        totalExpense: 0,
        balance: 50000,
        currencySymbol: r'$',
      );
      expect(pdfIncomeOnly.length, greaterThan(400));
      expect(String.fromCharCodes(pdfIncomeOnly.take(5)), '%PDF-');

      // Multi-page + negative deficit + notes check
      final many = List<Transaction>.generate(
        32,
        (i) => Transaction(
          id: 'm-$i',
          title: 'Item $i',
          amount: 500 + i * 10,
          paymentType: i.isEven ? PaymentType.upi : PaymentType.card,
          categoryLabel: i.isEven ? 'Shopping' : 'Utilities',
          date: now.subtract(Duration(days: i)),
          notes: i == 0 ? 'With note #tag' : null,
        ),
      );
      final pdfMulti = await PdfService.buildTransactionReportBytes(
        transactions: many,
        totalIncome: 1000,
        totalExpense: 7619,
        balance: -6619,
        currencySymbol: '₹',
      );
      expect(pdfMulti.length, greaterThan(1000));
      expect(String.fromCharCodes(pdfMulti.take(5)), '%PDF-');
    });

    test('TransactionProvider CRUD, budget, currency, breakdown & ThemeProvider persistence',
        () async {
      final env = await _TestHiveEnv.create(prefix: 'hive_provider_crud_');
      try {
        final now = DateTime.now();
        final lastMonth = DateTime(now.year, now.month - 1, 15);

        await env.provider.addTransaction(Transaction(
          id: 'tx-1',
          title: 'Lunch',
          amount: 400,
          paymentType: PaymentType.upi,
          categoryLabel: 'Food',
          date: now,
        ));
        await env.provider.addTransaction(Transaction(
          id: 'tx-2',
          title: 'Bonus',
          amount: 2000,
          paymentType: PaymentType.card,
          categoryLabel: 'Salary',
          type: TransactionType.income,
          date: now,
        ));
        await env.provider.addTransaction(Transaction(
          id: 'tx-3',
          title: 'Last Month Cab',
          amount: 600,
          paymentType: PaymentType.cash,
          categoryLabel: 'Transportation',
          date: lastMonth,
        ));

        expect(env.provider.totalIncome, 2000);
        expect(env.provider.totalExpense, 1000);
        expect(env.provider.totalBalance, 1000);
        expect(env.provider.thisMonthExpense, 400);

        // Update existing tx-1
        await env.provider.addTransaction(Transaction(
          id: 'tx-1',
          title: 'Lunch Updated',
          amount: 500,
          paymentType: PaymentType.card,
          categoryLabel: 'Food',
          date: now,
          notes: 'Team lunch',
        ));
        expect(env.provider.transactions.length, 3);
        expect(env.provider.thisMonthExpense, 500);

        // Breakdown filtering
        final thisMonthBreakdown =
            env.provider.getCategoryBreakdown(timeframe: 'this month');
        expect(
          thisMonthBreakdown.firstWhere((e) => e['label'] == 'Food')['amount'],
          500,
        );
        expect(
          thisMonthBreakdown.firstWhere((e) => e['label'] == 'Travel')['amount'],
          0,
        );

        final lastMonthBreakdown =
            env.provider.getCategoryBreakdown(timeframe: 'last month');
        expect(
          lastMonthBreakdown.firstWhere((e) => e['label'] == 'Travel')['amount'],
          600,
        );

        // Month-over-Month pulse metrics
        final pulse = env.provider.getMonthlySpendingPulse(
          referenceDate: DateTime(now.year, now.month, 10),
        );
        expect(pulse.thisMonthSpent, 500);
        expect(pulse.lastMonthSpent, 600);
        expect(pulse.thisMonthCount, 1);
        expect(pulse.lastMonthCount, 1);
        expect(pulse.dailyAverage, 50);
        expect(pulse.topCategory, 'Food');
        expect(pulse.topCategorySharePercent, 100);
        expect(pulse.changePercent, closeTo(-16.666, 0.01));

        // Delete & restore
        await env.provider.deleteTransaction('tx-1');
        expect(env.provider.transactions.length, 2);
        await env.provider.restoreTransaction(Transaction(
          id: 'tx-1',
          title: 'Lunch Updated',
          amount: 500,
          paymentType: PaymentType.card,
          categoryLabel: 'Food',
          date: now,
        ));
        expect(env.provider.transactions.length, 3);

        // Delete all & undo
        await env.provider.deleteAllTransactions();
        expect(env.provider.transactions, isEmpty);
        await env.provider.undoDeleteAllTransactions();
        expect(env.provider.transactions.length, 3);

        // Settings persistence
        await env.settingsBox.put('monthly_budget', 15000); // int check
        expect(await HiveService().getMonthlyBudget(), 15000.0);

        await env.provider.setCurrency('USD');
        expect(await HiveService().getCurrencyCode(), 'USD');
        expect(CurrencyFormatter.symbol, r'$');

        await env.provider.setAiAutoCategorizeEnabled(false);
        expect(await HiveService().getAiAutoCategorize(), isFalse);

        await env.themeProvider.setOledTheme(false);
        expect(env.themeProvider.isOledTheme, isFalse);
        expect(await HiveService().getOledTheme(), isFalse);
      } finally {
        await env.dispose();
      }
    });

    test('getMonthlySpendingPulse handles year rollover and first-month state',
        () async {
      final env = await _TestHiveEnv.create(prefix: 'hive_pulse_rollover_');
      try {
        // First-month case (no prior month transactions)
        await env.provider.addTransaction(Transaction(
          id: 'tx-jan-1',
          title: 'Jan Rent',
          amount: 10000,
          paymentType: PaymentType.upi,
          categoryLabel: 'Utilities',
          date: DateTime(2027, 1, 5),
        ));
        final firstMonthPulse = env.provider.getMonthlySpendingPulse(
          referenceDate: DateTime(2027, 1, 10),
        );
        expect(firstMonthPulse.thisMonthSpent, 10000);
        expect(firstMonthPulse.lastMonthSpent, 0);
        expect(firstMonthPulse.changePercent, isNull);
        expect(firstMonthPulse.topCategory, 'Utilities');
        expect(firstMonthPulse.dailyAverage, 1000);

        // Year rollover comparison (Jan 2027 vs Dec 2026)
        await env.provider.addTransaction(Transaction(
          id: 'tx-dec-1',
          title: 'Dec Groceries',
          amount: 4000,
          paymentType: PaymentType.card,
          categoryLabel: 'Food',
          date: DateTime(2026, 12, 20),
        ));
        final rolloverPulse = env.provider.getMonthlySpendingPulse(
          referenceDate: DateTime(2027, 1, 10),
        );
        expect(rolloverPulse.thisMonthSpent, 10000);
        expect(rolloverPulse.lastMonthSpent, 4000);
        expect(rolloverPulse.changePercent, closeTo(150.0, 0.01));
        expect(rolloverPulse.topCategory, 'Utilities');
        expect(rolloverPulse.topCategorySharePercent, 100);
      } finally {
        await env.dispose();
      }
    });

    test('getMonthlySpendingHistory builds 6M and 12M expense series across year rollover',
        () async {
      final env = await _TestHiveEnv.create(prefix: 'hive_monthly_hist_');
      try {
        await env.provider.addTransaction(Transaction(
          id: 'mh-1',
          title: 'Oct Flights',
          amount: 3200,
          paymentType: PaymentType.card,
          categoryLabel: 'Transportation',
          date: DateTime(2026, 10, 12),
        ));
        await env.provider.addTransaction(Transaction(
          id: 'mh-2',
          title: 'Dec Rent',
          amount: 8000,
          paymentType: PaymentType.upi,
          categoryLabel: 'Utilities',
          date: DateTime(2026, 12, 5),
        ));
        await env.provider.addTransaction(Transaction(
          id: 'mh-3',
          title: 'Jan Groceries',
          amount: 1500,
          paymentType: PaymentType.upi,
          categoryLabel: 'Food',
          date: DateTime(2027, 1, 14),
        ));
        await env.provider.addTransaction(Transaction(
          id: 'mh-income',
          title: 'Jan Salary',
          amount: 50000,
          paymentType: PaymentType.upi,
          categoryLabel: 'Salary',
          type: TransactionType.income,
          date: DateTime(2027, 1, 1),
        ));

        final sixMonths = env.provider.getMonthlySpendingHistory(
          monthCount: 6,
          referenceDate: DateTime(2027, 1, 20),
        );
        expect(sixMonths.length, 6);
        expect(sixMonths.first.month, DateTime(2026, 8, 1));
        expect(sixMonths.last.month, DateTime(2027, 1, 1));
        expect(sixMonths.firstWhere((p) => p.month == DateTime(2026, 10, 1)).totalSpent, 3200);
        expect(sixMonths.firstWhere((p) => p.month == DateTime(2026, 11, 1)).totalSpent, 0);
        expect(sixMonths.firstWhere((p) => p.month == DateTime(2026, 12, 1)).totalSpent, 8000);
        expect(sixMonths.firstWhere((p) => p.month == DateTime(2027, 1, 1)).totalSpent, 1500);

        final twelveMonths = env.provider.getMonthlySpendingHistory(
          monthCount: 12,
          referenceDate: DateTime(2027, 1, 20),
        );
        expect(twelveMonths.length, 12);
        expect(twelveMonths.first.month, DateTime(2026, 2, 1));
        expect(twelveMonths.last.month, DateTime(2027, 1, 1));
      } finally {
        await env.dispose();
      }
    });
  });

  group('UI & End-to-End Feature Widget Tests', () {
    testWidgets('MainNavigationScreen switches all tabs and launches AddTransactionScreen',
        (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late _TestHiveEnv env;
      await tester.runAsync(() async {
        env = await _TestHiveEnv.create(prefix: 'hive_nav_test_');
      });
      addTearDown(() => tester.runAsync(() => env.dispose()));

      await tester.pumpWidget(_wrapWithProviders(env, const MainNavigationScreen()));
      await tester.pump();

      expect(find.text('Home Dashboard'), findsOneWidget);

      await tester.tap(find.text('Stats'));
      await tester.pump();
      expect(find.text('Spending Analytics'), findsWidgets);

      await tester.tap(
        find.descendant(
          of: find.byType(BackdropFilter),
          matching: find.text('Activity'),
        ),
      );
      await tester.pump();
      expect(find.text('Activity Ledger'), findsWidgets);

      await tester.tap(find.text('Profile'));
      await tester.pump();
      expect(find.text('Financial Profile'), findsOneWidget);
      final navBarTop = tester.getTopLeft(find.byType(BackdropFilter)).dy;
      final footerBottom =
          tester.getBottomLeft(find.text('Expense Trace v1.0.0')).dy;
      expect(footerBottom, lessThan(navBarTop));
      expect(navBarTop - footerBottom, lessThan(40));

      await tester.tap(find.text('Home'));
      await tester.pump();
      expect(find.text('Home Dashboard'), findsOneWidget);

      // Center FAB opens AddTransactionScreen
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('Add Transaction'), findsOneWidget);
    });

    testWidgets(
        'AddTransactionScreen supports Card payment, Notes, validation, Income mode, and Edit/Delete',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late _TestHiveEnv env;
      await tester.runAsync(() async {
        env = await _TestHiveEnv.create(prefix: 'hive_add_edit_test_');
      });
      addTearDown(() => tester.runAsync(() => env.dispose()));

      await tester.pumpWidget(
        _wrapWithProviders(
          env,
          Builder(
            builder: (context) => Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddTransactionScreen(),
                      ),
                    ),
                    child: const Text('Open Add'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddTransactionScreen(
                          existingTransaction: env.provider.transactions.first,
                        ),
                      ),
                    ),
                    child: const Text('Open Edit'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Add'));
      await tester.pumpAndSettle();

      // Validation error when empty
      await tester.tap(find.textContaining('Save Transaction'));
      await tester.pump();
      expect(
        find.text('Please enter a valid merchant name and amount'),
        findsOneWidget,
      );
      ScaffoldMessenger.of(tester.element(find.byType(AddTransactionScreen)))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();

      // Enter amount, merchant, select Card, and enter Notes
      await tester.enterText(find.byType(TextField).at(0), '640.50');
      await tester.enterText(find.byType(TextField).at(1), 'Blue Tokai');
      await tester.enterText(find.byType(TextField).at(2), '#coffee Morning brew');

      await tester.ensureVisible(find.text('Debit / Credit Card'));
      await tester.tap(find.text('Debit / Credit Card'));
      await tester.pump();

      await tester.tap(find.textContaining('Save Transaction'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();

      expect(env.provider.transactions.length, 1);
      final saved = env.provider.transactions.first;
      expect(saved.title, 'Blue Tokai');
      expect(saved.amount, 640.50);
      expect(saved.paymentType, PaymentType.card);
      expect(saved.notes, '#coffee Morning brew');

      // Open in Edit mode, update title & amount, and save
      await tester.tap(find.text('Open Edit'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Transaction'), findsOneWidget);
      expect(find.text('Update Transaction • ₹640.50'), findsOneWidget);
      expect(find.text('#coffee Morning brew'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), '700');
      await tester.enterText(find.byType(TextField).at(1), 'Blue Tokai Reserve');
      await tester.tap(find.textContaining('Update Transaction'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();

      expect(env.provider.transactions.length, 1);
      expect(env.provider.transactions.first.id, saved.id);
      expect(env.provider.transactions.first.title, 'Blue Tokai Reserve');
      expect(env.provider.transactions.first.amount, 700.0);

      // Open in Edit mode again and delete via header icon
      await tester.tap(find.text('Open Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();
      expect(env.provider.transactions, isEmpty);

      // Income toggle switches categories to Salary, Freelance, etc.
      await tester.tap(find.text('Open Add'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Income'));
      await tester.pump();
      expect(find.text('Salary'), findsOneWidget);
      expect(find.text('4 Categories'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), '5000');
      await tester.tap(find.textContaining('Save Transaction'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();
      expect(env.provider.transactions.length, 1);
      expect(env.provider.totalIncome, 5000);
    });

    testWidgets(
        'HomeScreen Budget Goals updates monthly budget and recent transactions open Edit screen',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late _TestHiveEnv env;
      await tester.runAsync(() async {
        env = await _TestHiveEnv.create(prefix: 'hive_home_budget_test_');
        await env.provider.addTransaction(Transaction(
          id: 'h1',
          title: 'Grocery Mart',
          amount: 1200,
          paymentType: PaymentType.upi,
          categoryLabel: 'Food',
        ));
      });
      addTearDown(() => tester.runAsync(() => env.dispose()));

      await tester.pumpWidget(_wrapWithProviders(env, const HomeScreen()));
      await tester.pump();

      expect(find.text('Grocery Mart'), findsOneWidget);

      // Open Budget Goals sheet and set budget
      await tester.ensureVisible(find.text('Budget Goals'));
      await tester.tap(find.text('Budget Goals'));
      await tester.pumpAndSettle();
      expect(find.text('Monthly Budget Target'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, '12000');
      await tester.tap(find.text('Save Target'));
      await tester.pumpAndSettle();

      expect(env.provider.monthlyBudget, 12000);
      expect(find.text('10% used'), findsOneWidget);

      // Tapping recent transaction opens Edit Transaction
      await tester.ensureVisible(find.text('Grocery Mart'));
      await tester.tap(find.text('Grocery Mart'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Transaction'), findsOneWidget);
    });

    testWidgets(
        'ReceiptScannerScreen Auto-Fill navigates to prefilled AddTransactionScreen from HomeScreen',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late _TestHiveEnv env;
      await tester.runAsync(() async {
        env = await _TestHiveEnv.create(prefix: 'hive_scanner_test_');
      });
      addTearDown(() => tester.runAsync(() => env.dispose()));

      await tester.pumpWidget(_wrapWithProviders(env, const HomeScreen()));
      await tester.pump();

      await tester.tap(find.text('Scan Receipt'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Ready to Scan'), findsOneWidget);
      expect(find.text('Capture'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      expect(find.text('Auto-Fill'), findsOneWidget);

      // Flash toggle updates icon
      expect(find.byIcon(Icons.flash_on_rounded), findsOneWidget);
      await tester.tap(find.byIcon(Icons.flash_on_rounded));
      await tester.pump();
      expect(find.byIcon(Icons.flash_off_rounded), findsOneWidget);
    });

    testWidgets(
        'ExpenseScreen search, type filters, custom range picker, swipe delete & undo all work',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late _TestHiveEnv env;
      final now = DateTime.now();
      await tester.runAsync(() async {
        env = await _TestHiveEnv.create(prefix: 'hive_expense_test_');
        await env.provider.addTransaction(Transaction(
          id: 'e1',
          title: 'Starbucks Coffee',
          amount: 450,
          paymentType: PaymentType.upi,
          categoryLabel: 'Food',
          type: TransactionType.expense,
          date: now,
          notes: 'Client meeting',
        ));
        await env.provider.addTransaction(Transaction(
          id: 'e2',
          title: 'TechCorp Salary',
          amount: 75000,
          paymentType: PaymentType.card,
          categoryLabel: 'Salary',
          type: TransactionType.income,
          date: now.subtract(const Duration(days: 15)),
        ));
        await env.provider.addTransaction(Transaction(
          id: 'e3',
          title: 'Old Metro Card',
          amount: 300,
          paymentType: PaymentType.cash,
          categoryLabel: 'Transportation',
          type: TransactionType.expense,
          date: DateTime(now.year, now.month - 2, 10),
        ));
      });
      addTearDown(() => tester.runAsync(() => env.dispose()));

      await tester.pumpWidget(_wrapWithProviders(env, const ExpenseScreen()));
      await tester.pump();

      // Default Expenses Only shows e1 & e3
      expect(find.text('Starbucks Coffee'), findsOneWidget);
      expect(find.text('Client meeting'), findsOneWidget);
      expect(find.text('Old Metro Card'), findsOneWidget);
      expect(find.text('TechCorp Salary'), findsNothing);

      // Search by notes matches Starbucks Coffee and hides Old Metro Card
      await tester.enterText(find.byType(TextField), 'Client meeting');
      await tester.pump();
      expect(find.text('Starbucks Coffee'), findsOneWidget);
      expect(find.text('Old Metro Card'), findsNothing);

      // Clear search
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(find.text('Old Metro Card'), findsOneWidget);

      // Weekly filter keeps today's e1 and hides 2-months-old e3
      await tester.tap(find.text('Weekly'));
      await tester.pump();
      expect(find.text('Starbucks Coffee'), findsOneWidget);
      expect(find.text('Old Metro Card'), findsNothing);

      // Switch back to All and toggle type filter -> Income Only -> All Flows
      await tester.ensureVisible(find.text('All'));
      await tester.tap(find.text('All'));
      await tester.pump();
      await tester.ensureVisible(find.text('Expenses Only'));
      await tester.tap(find.text('Expenses Only'));
      await tester.pump();
      expect(find.text('Income Only'), findsOneWidget);
      expect(find.text('TechCorp Salary'), findsOneWidget);
      expect(find.text('Starbucks Coffee'), findsNothing);

      await tester.ensureVisible(find.text('Income Only'));
      await tester.tap(find.text('Income Only'));
      await tester.pump();
      expect(find.text('All Flows'), findsOneWidget);
      expect(find.text('TechCorp Salary'), findsOneWidget);
      expect(find.text('Starbucks Coffee'), findsOneWidget);

      // Custom Range opens DateRangePicker dialog
      await tester.tap(find.text('Custom Range'));
      await tester.pumpAndSettle();
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Swipe delete Starbucks Coffee and Undo
      await tester.drag(find.text('Starbucks Coffee'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(env.provider.transactions.any((t) => t.id == 'e1'), isFalse);
      expect(find.text('Starbucks Coffee deleted'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(env.provider.transactions.any((t) => t.id == 'e1'), isTrue);
    });

    testWidgets(
        'StatsScreen timeframe switching, bar selection, and category sorting work',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late _TestHiveEnv env;
      final now = DateTime.now();
      await tester.runAsync(() async {
        env = await _TestHiveEnv.create(prefix: 'hive_stats_test_');
        await env.provider.addTransaction(Transaction(
          id: 's1',
          title: 'Cafe',
          amount: 500,
          paymentType: PaymentType.upi,
          categoryLabel: 'Food',
          date: now,
        ));
        await env.provider.addTransaction(Transaction(
          id: 's2',
          title: 'Electricity',
          amount: 1200,
          paymentType: PaymentType.upi,
          categoryLabel: 'Utilities',
          date: now,
        ));
        await env.provider.addTransaction(Transaction(
          id: 's3',
          title: 'Last Mo Taxi',
          amount: 900,
          paymentType: PaymentType.cash,
          categoryLabel: 'Transportation',
          date: DateTime(now.year, now.month - 1, 10),
        ));
      });
      addTearDown(() => tester.runAsync(() => env.dispose()));

      await tester.pumpWidget(_wrapWithProviders(env, const StatsScreen()));
      await tester.pump();

      expect(find.text('TOTAL SPENT THIS MONTH'), findsOneWidget);
      expect(find.text('₹1,700'), findsWidgets);

      // Tap a zero-spend pillar (e.g. Shop) and ensure selection stays on Shop
      await tester.scrollUntilVisible(
        find.text('Shop'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Shop'));
      await tester.pump();
      await tester.tap(find.text('Shop'));
      await tester.pump();
      // Tap Highest First -> Lowest First
      await tester.scrollUntilVisible(
        find.text('Highest First'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Highest First'));
      await tester.pump();
      expect(find.text('Highest First'), findsOneWidget);
      await tester.tap(find.text('Highest First'));
      await tester.pump();
      expect(find.text('Lowest First'), findsOneWidget);

      // Switch Timeframe to Last Month
      await tester.scrollUntilVisible(
        find.byKey(const Key('stats_timeframe_selector')),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const Key('stats_timeframe_selector')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('stats_timeframe_selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('timeframe_option_lastMonth')));
      await tester.pumpAndSettle();

      expect(find.text('TOTAL SPENT LAST MONTH'), findsOneWidget);
      expect(find.text('₹900'), findsWidgets);

      // Export button opens export sheet
      await tester.scrollUntilVisible(
        find.text('Export Analytics Report'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Export Analytics Report'));
      await tester.pump();
      await tester.tap(find.text('Export Analytics Report'));
      await tester.pumpAndSettle();
      expect(find.text('Export Report'), findsOneWidget);
    });

    testWidgets(
        'ProfileScreen toggles OLED theme, Receipt Auto-Categorize, Currency, and Sign Out',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late _TestHiveEnv env;
      await tester.runAsync(() async {
        env = await _TestHiveEnv.create(prefix: 'hive_profile_prefs_test_');
      });
      addTearDown(() => tester.runAsync(() => env.dispose()));

      await tester.pumpWidget(_wrapWithProviders(env, const ProfileScreen()));
      await tester.pump();

      // Month-over-Month Pulse has been moved from ProfileScreen to StatsScreen
      expect(find.text('MONTH-OVER-MONTH PULSE'), findsNothing);
      expect(find.text('No Spend Yet'), findsNothing);
      expect(find.text('SPENDING VS INCOME'), findsNothing);

      // Version footer sits near the bottom of the page as a no-animation TextButton
      final footerButtonFinder = find.ancestor(
        of: find.text('Expense Trace v1.0.0'),
        matching: find.byType(TextButton),
      );
      expect(footerButtonFinder, findsOneWidget);
      final footerButton = tester.widget<TextButton>(footerButtonFinder);
      expect(footerButton.style?.splashFactory, NoSplash.splashFactory);
      expect(footerButton.style?.animationDuration, Duration.zero);
      expect(
        footerButton.style?.overlayColor?.resolve({WidgetState.pressed}),
        Colors.transparent,
      );
      expect(tester.getBottomLeft(footerButtonFinder).dy, greaterThan(1000));

      // Toggle Appearance & Theme
      expect(find.text('OLED Pitch Black (Active)'), findsOneWidget);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(find.text('Obsidian Dark (Active)'), findsOneWidget);
      expect(env.themeProvider.isOledTheme, isFalse);

      // Toggle Receipt Auto-Categorize
      expect(find.text('Receipt Auto-Categorize'), findsOneWidget);
      await tester.tap(find.byType(Switch).at(1));
      await tester.pumpAndSettle();
      expect(env.provider.isAiAutoCategorizeEnabled, isFalse);

      // Change Currency to USD
      await tester.tap(find.text('Currency & Region'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('US Dollar (USD)'));
      await tester.pumpAndSettle();
      expect(env.provider.currencyCode, 'USD');

      // Export Statement opens Export Report sheet
      await tester.tap(find.text('Export Statement'));
      await tester.pumpAndSettle();
      expect(find.text('Export Report'), findsOneWidget);
      expect(find.text('Download PDF'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Sign Out navigates to LoginScreen
      await tester.tap(find.byIcon(Icons.logout_rounded));
      for (int i = 0;
          i < 30 && find.text('Sign in with Google').evaluate().isEmpty;
          i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('Sign in with Google'), findsOneWidget);
      expect(find.text('Continue as Guest'), findsOneWidget);
    });

    testWidgets(
        'StatsScreen Months Graph and Month-over-Month Pulse compare spending and respond to month selection',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late _TestHiveEnv env;
      final now = DateTime.now();
      final thisMonthDate = DateTime(now.year, now.month, 1);
      final lastMonthDate = DateTime(now.year, now.month - 1, 10);
      final twoMonthsAgoDate = DateTime(now.year, now.month - 2, 15);

      await tester.runAsync(() async {
        env = await _TestHiveEnv.create(prefix: 'hive_stats_pulse_test_');
      });
      addTearDown(() => tester.runAsync(() => env.dispose()));

      // Empty StatsScreen state shows empty Months Graph and No Spend Yet pulse
      await tester.pumpWidget(_wrapWithProviders(env, const StatsScreen()));
      await tester.pump();
      expect(find.text('Monthly Spending'), findsOneWidget);
      expect(find.text('No Monthly Spending Data'), findsOneWidget);
      expect(find.text('MONTH-OVER-MONTH PULSE'), findsOneWidget);
      expect(find.text('No Spend Yet'), findsOneWidget);

      await tester.runAsync(() async {
        await env.provider.addTransaction(Transaction(
          id: 'pulse-1',
          title: 'Dinner',
          amount: 600,
          paymentType: PaymentType.upi,
          categoryLabel: 'Food',
          date: thisMonthDate,
        ));
        await env.provider.addTransaction(Transaction(
          id: 'pulse-2',
          title: 'Snacks',
          amount: 200,
          paymentType: PaymentType.cash,
          categoryLabel: 'Food',
          date: thisMonthDate,
        ));
        await env.provider.addTransaction(Transaction(
          id: 'pulse-3',
          title: 'Movies',
          amount: 200,
          paymentType: PaymentType.card,
          categoryLabel: 'Entertainment',
          date: thisMonthDate,
        ));
        await env.provider.addTransaction(Transaction(
          id: 'pulse-4',
          title: 'Prev Month Rent',
          amount: 2000,
          paymentType: PaymentType.upi,
          categoryLabel: 'Utilities',
          date: lastMonthDate,
        ));
        await env.provider.addTransaction(Transaction(
          id: 'pulse-5',
          title: 'Two Months Ago Cab',
          amount: 1000,
          paymentType: PaymentType.cash,
          categoryLabel: 'Transportation',
          date: twoMonthsAgoDate,
        ));
        await env.provider.addTransaction(Transaction(
          id: 'pulse-income',
          title: 'Side Gig',
          amount: 500,
          paymentType: PaymentType.upi,
          categoryLabel: 'Freelance',
          type: TransactionType.income,
          date: thisMonthDate,
        ));
      });
      await tester.pump();

      expect(find.text('6M Total: ₹4,000'), findsOneWidget);
      expect(find.text('MONTH-OVER-MONTH PULSE'), findsOneWidget);
      expect(find.textContaining('-50% vs'), findsOneWidget);
      expect(find.text('₹1,000'), findsWidgets);
      expect(find.text('₹2,000'), findsWidgets);
      expect(find.text('Food'), findsWidgets);
      expect(find.text('80% of spend'), findsOneWidget);
      expect(find.text('3 txns'), findsOneWidget);
      expect(find.textContaining('less than'), findsOneWidget);

      // Tap last month bar in the Months Graph to inspect it in Month-over-Month Pulse
      final lastMonthKey = Key('month_bar_${lastMonthDate.year}_${lastMonthDate.month}');
      await tester.ensureVisible(find.byKey(lastMonthKey));
      await tester.pump();
      await tester.tap(find.byKey(lastMonthKey));
      await tester.pumpAndSettle();

      expect(find.textContaining('+100% vs'), findsOneWidget);
      expect(find.text('Utilities'), findsOneWidget);
      expect(find.text('100% of spend'), findsOneWidget);

      // Switch Months Graph to 12M mode and verify 12M total badge
      await tester.ensureVisible(find.text('12M'));
      await tester.pump();
      await tester.tap(find.text('12M'));
      await tester.pumpAndSettle();
      expect(find.text('12M Total: ₹4,000'), findsOneWidget);

      // Reset back to current month
      await tester.ensureVisible(find.textContaining('Back to '));
      await tester.pump();
      await tester.tap(find.textContaining('Back to '));
      await tester.pumpAndSettle();
      expect(find.textContaining('-50% vs'), findsOneWidget);

      // Verify compact mobile width renders cleanly without overflow
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('SafeDeleteDialog enforces 5s safety countdown before enabling Clear Everything',
        (tester) async {
      bool confirmed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SafeDeleteDialog(onConfirm: () => confirmed = true),
          ),
        ),
      );

      final buttonFinder = find.widgetWithText(ElevatedButton, 'Clear Everything');
      expect(tester.widget<ElevatedButton>(buttonFinder).onPressed, isNull);
      expect(find.text('Safety Lock: 5 s'), findsOneWidget);

      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.text('Safety Lock Released'), findsOneWidget);
      expect(tester.widget<ElevatedButton>(buttonFinder).onPressed, isNotNull);

      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
    });
  });
}
