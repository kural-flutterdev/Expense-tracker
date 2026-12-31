import 'package:hive/hive.dart';
import '../models/transaction.dart';

class HiveService {
  final Box<Transaction> transactionBox = Hive.box<Transaction>('transactions');

  int get cachedTransactionCount =>
      Hive.isBoxOpen('transactions') ? transactionBox.length : 0;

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

  Future<void> replaceAll(List<Transaction> transactions) async {
    await transactionBox.clear();
    if (transactions.isNotEmpty) {
      await transactionBox.putAll({
        for (final tx in transactions) tx.id: tx,
      });
    }
  }

  Future<void> saveCachedUid(String? uid) async {
    final box = await Hive.openBox('app_settings');
    if (uid != null && uid.isNotEmpty) {
      await box.put('cached_uid', uid);
    } else {
      await box.delete('cached_uid');
    }
  }

  Future<String?> getCachedUid() async {
    final box = await Hive.openBox('app_settings');
    final val = box.get('cached_uid');
    if (val is String && val.isNotEmpty) return val;
    return null;
  }

  Future<void> saveMonthlyBudget(double budget) async {
    final box = await Hive.openBox('app_settings');
    await box.put('monthly_budget', budget);
  }

  Future<double?> getMonthlyBudget() async {
    final box = await Hive.openBox('app_settings');
    final val = box.get('monthly_budget');
    if (val is num) return val.toDouble();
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

  Future<void> saveOledTheme(bool isOled) async {
    final box = await Hive.openBox('app_settings');
    await box.put('oled_theme', isOled);
  }

  Future<bool?> getOledTheme() async {
    final box = await Hive.openBox('app_settings');
    final val = box.get('oled_theme');
    if (val is bool) return val;
    return null;
  }
}
