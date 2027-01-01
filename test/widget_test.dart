import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:expense_trace/models/transaction.dart';
import 'package:expense_trace/models/transaction_type.dart';
import 'package:expense_trace/models/payment_type.dart';
import 'package:expense_trace/services/auth_service.dart';
import 'package:expense_trace/services/hive_service.dart';
import 'package:expense_trace/services/ocr_service.dart';
import 'package:expense_trace/utilities/currency_formatter.dart';
import 'package:expense_trace/utilities/transaction_provider.dart';
import 'package:expense_trace/view/expense_screen.dart';
import 'package:expense_trace/view/home_screen.dart';
import 'package:expense_trace/view/login_screen.dart';
import 'package:expense_trace/view/profile_screen.dart';
import 'package:expense_trace/view/splash_screen.dart';
import 'package:expense_trace/widgets/transaction_flipper.dart';

void main() {
  group('Expense Trace Unit Tests', () {
    test('Transaction creation and formatting test', () {
      final tx = Transaction(
        id: 'test-1',
        title: 'Starbucks Coffee',
        amount: 450.0,
        paymentType: PaymentType.upi,
        categoryLabel: 'food',
        type: TransactionType.expense,
      );

      expect(tx.title, 'Starbucks Coffee');
      expect(tx.amount, 450.0);
      expect(tx.paymentType, PaymentType.upi);
      expect(tx.type, TransactionType.expense);
      expect(CurrencyFormatter.format(tx.amount), '₹450');
      expect(CurrencyFormatter.format(450.50), '₹450.50');
    });

    test('Transaction serialization test', () {
      final tx = Transaction(
        id: 'test-2',
        title: 'Salary Deposit',
        amount: 85000.0,
        paymentType: PaymentType.card,
        categoryLabel: 'salary',
        type: TransactionType.income,
      );

      final map = tx.toMap();
      expect(map['title'], 'Salary Deposit');
      expect(map['amount'], 85000.0);
      expect(map['paymentType'], 'card');

      final deserialized = Transaction.fromMap(map);
      expect(deserialized.id, 'test-2');
      expect(deserialized.title, 'Salary Deposit');
      expect(deserialized.paymentType, PaymentType.card);
      expect(deserialized.type, TransactionType.income);

      // Handles docId fallback and Timestamp-like toDate() values
      final legacyTx = Transaction.fromMap({
        'title': 'Legacy Gift',
        'amount': 1000,
        'date': _FakeTimestamp(DateTime(2026, 4, 16)),
        'category': 'gift',
        'paymentType': 'upi',
        'type': 'income',
      }, docId: 'doc-99');
      expect(legacyTx.id, 'doc-99');
      expect(legacyTx.date, DateTime(2026, 4, 16));
      expect(legacyTx.type, TransactionType.income);
    });

    test('Session persistence saves and clears correctly in auth_box', () async {
      final tempDir = await Directory.systemTemp.createTemp('hive_auth_test_');
      Hive.init(tempDir.path);
      await Hive.openBox(AuthService.authBoxName);

      final authService = AuthService();
      expect(authService.isGuestSession, isFalse);
      expect(authService.isSessionActive, isFalse);

      await authService.saveSession(
        isGuest: true,
        provider: 'guest',
        name: 'Guest User',
        email: 'guest@expensetrace.local',
      );

      expect(authService.isSessionActive, isTrue);
      expect(authService.isGuestSession, isTrue);
      expect(authService.savedUserName, 'Guest User');
      expect(authService.savedUserEmail, 'guest@expensetrace.local');

      // Clear session
      final box = Hive.box(AuthService.authBoxName);
      await box.clear();

      expect(authService.isGuestSession, isFalse);
      expect(authService.isSessionActive, isFalse);

      await box.close();
      await tempDir.delete(recursive: true);
    });

    test('CurrencyFormatter defaults to INR and switches currencies', () {
      CurrencyFormatter.setCurrency(CurrencyFormatter.defaultCurrencyCode);
      expect(CurrencyFormatter.currentCurrency.code, 'INR');
      expect(CurrencyFormatter.symbol, '₹');
      expect(
        CurrencyFormatter.currentCurrency.displaySubtitle,
        'Indian Rupee (₹ INR) / Asia-Kolkata',
      );
      expect(CurrencyFormatter.format(1250), '₹1,250');

      CurrencyFormatter.setCurrency('USD');
      expect(CurrencyFormatter.currentCurrency.code, 'USD');
      expect(CurrencyFormatter.symbol, r'$');
      expect(CurrencyFormatter.format(1250), r'$1,250');
      expect(CurrencyFormatter.format(1250.5), r'$1,250.50');

      CurrencyFormatter.setCurrency('EUR');
      expect(CurrencyFormatter.symbol, '€');
      expect(CurrencyFormatter.format(99), '€99');

      // Reset to default INR
      CurrencyFormatter.setCurrency(CurrencyFormatter.defaultCurrencyCode);
      expect(CurrencyFormatter.currentCurrency.code, 'INR');
    });

    test('OcrService.inferCategory classifies receipts accurately', () {
      expect(
        OcrService.inferCategory('Order #4821 Total ₹450', title: 'Starbucks Coffee'),
        'Food',
      );
      expect(
        OcrService.inferCategory('Trip fare Uber India'),
        'Transportation',
      );
      expect(
        OcrService.inferCategory('Apollo Pharmacy Tax Invoice'),
        'Health',
      );
      expect(
        OcrService.inferCategory('Airtel Fiber Broadband Bill'),
        'Utilities',
      );
      expect(
        OcrService.inferCategory('Random Store Receipt'),
        'Shopping',
      );
      expect(
        OcrService.inferCategory('Miscellaneous Payment Voucher'),
        'Others',
      );
    });

    testWidgets('SplashScreen renders hero emblem and EXPENSE TRACE title',
        (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(home: SplashScreen()),
      );
      await tester.pump(const Duration(milliseconds: 1000));

      expect(find.text('EXPENSE TRACE'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    test('AuthService clears legacy demo sessions and omits fake guest email',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('hive_legacy_auth_test_');
      Hive.init(tempDir.path);
      final box = await Hive.openBox(AuthService.authBoxName);
      final authService = AuthService();

      await authService.saveSession(
        isGuest: true,
        provider: 'apple',
        name: 'Apple User',
        email: 'user@icloud.com',
      );
      expect(authService.isSessionActive, isFalse);

      await authService.clearLegacyDemoSession();
      expect(box.isEmpty, isTrue);

      await authService.saveSession(
        isGuest: true,
        provider: 'guest',
        name: 'Guest User',
        email: 'guest@expensetrace.local',
      );
      await authService.clearLegacyDemoSession();
      expect(authService.isSessionActive, isTrue);
      expect(authService.isGuestSession, isTrue);
      expect(authService.savedUserName, 'Guest User');
      expect(authService.savedUserEmail, isNull);

      await box.close();
      await tempDir.delete(recursive: true);
    });

    test('TransactionProvider defaults to empty state without dummy budget or seeds',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('hive_provider_test_');
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(TransactionAdapter());
      if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(PaymentTypeAdapter());
      if (!Hive.isAdapterRegistered(2)) {
        Hive.registerAdapter(TransactionTypeAdapter());
      }

      final txBox = await Hive.openBox<Transaction>('transactions');
      final settingsBox = await Hive.openBox('app_settings');

      // Seed legacy dummy data and real user data directly into Hive
      await txBox.put(
        'seed_dummy_1',
        Transaction(
          id: 'seed_dummy_1',
          title: 'Dummy Coffee',
          amount: 250.0,
          paymentType: PaymentType.upi,
          categoryLabel: 'food',
        ),
      );
      await txBox.put(
        'user_tx_1',
        Transaction(
          id: 'user_tx_1',
          title: 'User Lunch',
          amount: 180.0,
          paymentType: PaymentType.upi,
          categoryLabel: 'food',
        ),
      );

      final provider = TransactionProvider();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(provider.hasMonthlyBudget, isFalse);
      expect(provider.monthlyBudget, 0.0);
      expect(provider.transactions.length, 1);
      expect(provider.transactions.first.id, 'user_tx_1');
      expect(txBox.containsKey('seed_dummy_1'), isFalse);

      await provider.addTransaction(
        Transaction(
          id: 'user_tx_2',
          title: 'Freelance Payout',
          amount: 1200.0,
          paymentType: PaymentType.upi,
          categoryLabel: 'freelance',
          type: TransactionType.income,
        ),
      );
      expect(provider.totalBalance, 1020.0);

      await provider.setMonthlyBudget(25000.0);
      expect(provider.hasMonthlyBudget, isTrue);
      expect(provider.monthlyBudget, 25000.0);

      // Verify HiveService cached_uid & replaceAll and AuthService.signOut behavior
      final hiveService = HiveService();
      await hiveService.replaceAll([
        Transaction(
          id: 'cloud_1',
          title: 'Cloud Item',
          amount: 500.0,
          paymentType: PaymentType.upi,
          categoryLabel: 'food',
        ),
      ]);
      await hiveService.saveCachedUid('uid-kural');
      expect(await hiveService.getCachedUid(), 'uid-kural');
      expect(txBox.length, 1);

      final authBox = await Hive.openBox(AuthService.authBoxName);
      final authService = AuthService();
      await authService.saveSession(
        isGuest: false,
        provider: 'google',
        name: 'Kural',
        uid: 'uid-kural',
      );
      await authService.signOut();
      expect(txBox.isEmpty, isTrue);
      expect(await hiveService.getCachedUid(), isNull);

      provider.dispose();
      await authBox.close();
      await txBox.close();
      await settingsBox.close();
      await tempDir.delete(recursive: true);
    });

    testWidgets('LoginScreen does not expose Apple demo sign-in', (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(home: LoginScreen()),
      );
      await tester.pump();

      expect(find.text('Sign in with Google'), findsOneWidget);
      expect(find.text('Continue as Guest'), findsOneWidget);
      expect(find.text('Continue with Apple ID'), findsNothing);
    });

    testWidgets(
        'HomeScreen, ExpenseScreen, ProfileScreen, and TransactionFlipper show only user data',
        (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late Directory tempDir;
      late Box<Transaction> txBox;
      late Box authBox;
      late Box settingsBox;
      late TransactionProvider provider;

      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('hive_ui_test_');
        Hive.init(tempDir.path);
        if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(TransactionAdapter());
        if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(PaymentTypeAdapter());
        if (!Hive.isAdapterRegistered(2)) {
          Hive.registerAdapter(TransactionTypeAdapter());
        }

        txBox = await Hive.openBox<Transaction>('transactions');
        authBox = await Hive.openBox(AuthService.authBoxName);
        settingsBox = await Hive.openBox('app_settings');

        await AuthService().saveSession(
          isGuest: true,
          provider: 'guest',
          name: 'Guest User',
        );

        provider = TransactionProvider();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });

      addTearDown(() async {
        provider.dispose();
        await tester.runAsync(() async {
          await txBox.close();
          await authBox.close();
          await settingsBox.close();
          await tempDir.delete(recursive: true);
        });
      });

      // 1. HomeScreen empty state
      await tester.pumpWidget(
        ChangeNotifierProvider<TransactionProvider>.value(
          value: provider,
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('No transactions for this month'), findsOneWidget);
      expect(find.text('Fresh month'), findsOneWidget);
      expect(find.text('Not set'), findsOneWidget);
      expect(find.text('Tap to set budget'), findsOneWidget);
      expect(find.textContaining('60,000'), findsNothing);

      // 2. ExpenseScreen empty state without '-12% vs Sep'
      await tester.pumpWidget(
        ChangeNotifierProvider<TransactionProvider>.value(
          value: provider,
          child: const MaterialApp(home: ExpenseScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('-12% vs Sep'), findsNothing);
      expect(find.text('No activity'), findsOneWidget);
      expect(find.text('0 Txns'), findsOneWidget);

      // 3. ProfileScreen without GPT-4V, v2.4.1, or guest@expensetrace.local
      await tester.pumpWidget(
        ChangeNotifierProvider<TransactionProvider>.value(
          value: provider,
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Guest User'), findsOneWidget);
      expect(find.text('Local Storage Only'), findsOneWidget);
      expect(find.text('Expense Trace v1.0.0'), findsOneWidget);
      expect(find.text('GPT-4V'), findsNothing);
      expect(find.text('AI Receipt Intelligence'), findsNothing);
      expect(find.textContaining('2.4.1'), findsNothing);
      expect(find.text('guest@expensetrace.local'), findsNothing);

      // 4. TransactionFlipper reflects real balance (0.00 when empty, never simulated 150.75/75.25)
      await tester.pumpWidget(
        ChangeNotifierProvider<TransactionProvider>.value(
          value: provider,
          child: const MaterialApp(home: Scaffold(body: TransactionFlipper())),
        ),
      );
      await tester.pump();
      expect(find.textContaining('150.75'), findsNothing);
      expect(find.textContaining('75.25'), findsNothing);
    });

    testWidgets(
        'ProfileScreen 7-tap on footer opens Developer Diagnostics and clears local cache',
        (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late Directory tempDir;
      late Box<Transaction> txBox;
      late Box authBox;
      late Box settingsBox;
      late TransactionProvider provider;

      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('hive_dev_diag_test_');
        Hive.init(tempDir.path);
        if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(TransactionAdapter());
        if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(PaymentTypeAdapter());
        if (!Hive.isAdapterRegistered(2)) {
          Hive.registerAdapter(TransactionTypeAdapter());
        }

        txBox = await Hive.openBox<Transaction>('transactions');
        authBox = await Hive.openBox(AuthService.authBoxName);
        settingsBox = await Hive.openBox('app_settings');

        await AuthService().saveSession(
          isGuest: true,
          provider: 'guest',
          name: 'Guest User',
        );

        await txBox.put(
          'diag_tx_1',
          Transaction(
            id: 'diag_tx_1',
            title: 'Test Coffee',
            amount: 120.0,
            paymentType: PaymentType.upi,
            categoryLabel: 'food',
          ),
        );

        provider = TransactionProvider();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });

      addTearDown(() async {
        provider.dispose();
        await tester.runAsync(() async {
          await authBox.close();
          await settingsBox.close();
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<TransactionProvider>.value(
          value: provider,
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pump();

      final footerFinder = find.text('Expense Trace v1.0.0');
      await tester.ensureVisible(footerFinder);
      await tester.pumpAndSettle();

      for (int i = 0; i < 6; i++) {
        await tester.tap(footerFinder);
        await tester.pump();
      }
      expect(find.text('Developer Diagnostics'), findsNothing);
      expect(find.text('1 more tap to open Developer Diagnostics'), findsOneWidget);

      await tester.tap(footerFinder);
      await tester.pumpAndSettle();

      expect(find.text('Developer Diagnostics'), findsOneWidget);
      expect(find.text('Local Only (Guest Mode)'), findsOneWidget);
      expect(find.text('None (Guest)'), findsOneWidget);
      expect(find.text('1 cached • 1 active'), findsOneWidget);
      expect(find.text('Force Sync / Reload'), findsOneWidget);
      expect(find.text('Clear Local Cache'), findsOneWidget);
      expect(find.text('Wipe All Transactions'), findsOneWidget);

      // Clear local cache from inside diagnostics sheet
      await tester.ensureVisible(find.text('Clear Local Cache'));
      await tester.tap(find.text('Clear Local Cache'));
      await tester.pumpAndSettle();
      expect(find.text('Clear Local Cache?'), findsOneWidget);

      await tester.tap(find.text('Clear Cache'));
      await tester.pumpAndSettle();
      expect(find.text('Clear Local Cache?'), findsNothing);
      for (int i = 0; i < 20 && (txBox.isNotEmpty || provider.transactions.isNotEmpty); i++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(txBox.isEmpty, isTrue);
      expect(find.text('0 cached • 0 active'), findsOneWidget);
      bool txClosed = false;
      txBox.close().whenComplete(() => txClosed = true);
      for (int i = 0; i < 20 && !txClosed; i++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pump();
      }
      expect(txClosed, isTrue);
      await tester.runAsync(() async {
        await authBox.close();
        await settingsBox.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    });
  });
}

class _FakeTimestamp {
  final DateTime _value;
  const _FakeTimestamp(this._value);
  DateTime toDate() => _value;
}
