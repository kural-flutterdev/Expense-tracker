import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive/hive.dart';
import 'package:expense_trace/models/transaction.dart';
import 'package:expense_trace/models/transaction_type.dart';
import 'package:expense_trace/models/payment_type.dart';
import 'package:expense_trace/services/auth_service.dart';
import 'package:expense_trace/services/ocr_service.dart';
import 'package:expense_trace/utilities/currency_formatter.dart';
import 'package:expense_trace/view/splash_screen.dart';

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
  });
}
