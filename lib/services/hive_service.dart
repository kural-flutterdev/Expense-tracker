import 'package:hive/hive.dart';
import '../models/transaction.dart';

class HiveService {
  final Box<Transaction> transactionBox = Hive.box<Transaction>('transactions');

  Future<void> addTransaction(Transaction transaction) async {
    await transactionBox.put(transaction.id, transaction);
  }

  Future<List<Transaction>> getTransactions() async {
    return transactionBox.values.toList();
  }

  Future<void> deleteTransaction(String id) async {
    await transactionBox.delete(id);
  }

  Future<void> updateTransaction(Transaction transaction) async {
    await transactionBox.put(transaction.id, transaction);
  }

  Future<void> clearAll() async {
    await transactionBox.clear();
  }

  Future<void> saveMonthlyBudget(double budget) async {
    final box = await Hive.openBox('app_settings');
    await box.put('monthly_budget', budget);
  }

  Future<double?> getMonthlyBudget() async {
    final box = await Hive.openBox('app_settings');
    final val = box.get('monthly_budget');
    if (val is double) return val;
    return null;
  }

  Future<void> saveCurrencyCode(String code) async {
    final box = await Hive.openBox('app_settings');
    await box.put('currency_code', code);
  }

  Future<String?> getCurrencyCode() async {
    final box = await Hive.openBox('app_settings');
    final val = box.get('currency_code');
    if (val is String && val.isNotEmpty) return val;
    return null;
  }

  Future<void> saveAiAutoCategorize(bool enabled) async {
    final box = await Hive.openBox('app_settings');
    await box.put('ai_auto_categorize', enabled);
  }

  Future<bool?> getAiAutoCategorize() async {
    final box = await Hive.openBox('app_settings');
    final val = box.get('ai_auto_categorize');
    if (val is bool) return val;
    return null;
  }
}
