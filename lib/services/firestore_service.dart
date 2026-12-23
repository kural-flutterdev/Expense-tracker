import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:expense_trace/services/auth_service.dart';
import 'package:expense_trace/services/hive_service.dart';
import 'package:flutter/foundation.dart';
import '../models/transaction.dart';

class FirestoreService {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  final _authService = AuthService();
  final _hiveService = HiveService();

  Future<void> addTransaction(Transaction transaction) async {
    final user = _authService.currentUser;

    if (user == null) return;

    await _hiveService.addTransaction(transaction);

    await _db
        .collection('users')
        .doc(user.uid)
        .collection('transactions')
        .doc(transaction.id)
        .set(transaction.toMap());
  }

  List<Transaction> _parseSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final list = <Transaction>[];
    for (final doc in snapshot.docs) {
      try {
        final tx = Transaction.fromMap(doc.data(), docId: doc.id);
        if (tx.deletedAt == null) {
          list.add(tx);
        }
      } catch (e) {
        debugPrint('Skipping malformed transaction ${doc.id}: $e');
      }
    }
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  Stream<({List<Transaction> transactions, bool isFromCache})> watchTransactions({
    String? uid,
  }) {
    final resolvedUid = uid ?? _authService.currentUser?.uid;
    if (resolvedUid == null || resolvedUid.isEmpty) {
      return const Stream.empty();
    }

    return _db
        .collection('users')
        .doc(resolvedUid)
        .collection('transactions')
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) => (
              transactions: _parseSnapshot(snapshot),
              isFromCache: snapshot.metadata.isFromCache,
            ));
  }

  Future<List<Transaction>> fetchTransactionsOnce({
    required String uid,
    Source source = Source.serverAndCache,
  }) async {
    final snapshot = await _db
        .collection('users')
        .doc(uid)
        .collection('transactions')
        .orderBy('date', descending: true)
        .get(GetOptions(source: source));
    return _parseSnapshot(snapshot);
  }

  Stream<List<Transaction>> getTransactions() {
    return watchTransactions().map((event) => event.transactions);
  }

  Future<void> deleteTransaction(String id) async {
    final user = _authService.currentUser;
    if (user == null) return;

    await _hiveService.deleteTransaction(id);
    await _db
        .collection('users')
        .doc(user.uid)
        .collection('transactions')
        .doc(id)
        .delete();
  }

  Future<void> restoreTransaction(
    String id,
    Map<String, dynamic> data,
  ) async {
    final user = _authService.currentUser;
    if (user == null) return;

    final transaction = Transaction.fromMap(data);
    await _hiveService.addTransaction(transaction);
    await _db
        .collection('users')
        .doc(user.uid)
        .collection('transactions')
        .doc(id)
        .set(data);
  }

  Future<void> deleteAllTransactions() async {
    final user = _authService.currentUser;
    if (user == null) return;

    final snapshot = await _db
        .collection('users')
        .doc(user.uid)
        .collection('transactions')
        .get();

    WriteBatch batch = _db.batch();
    final now = DateTime.now().toIso8601String();
    for (var doc in snapshot.docs) {
      batch.update(doc.reference, {'deletedAt': now});
    }
    
    await batch.commit();
    // We keep Hive in sync by clearing it (or updating it)
    await _hiveService.clearAll(); 
  }

  Future<void> undoDeleteAllTransactions() async {
    final user = _authService.currentUser;
    if (user == null) return;

    final snapshot = await _db
        .collection('users')
        .doc(user.uid)
        .collection('transactions')
        .where('deletedAt', isNull: false)
        .get();

    WriteBatch batch = _db.batch();
    for (var doc in snapshot.docs) {
      batch.update(doc.reference, {'deletedAt': null});
    }
    
    await batch.commit();
    // No need to manually update Hive here as the stream will rebuild and Hive will eventually sync
  }
}
