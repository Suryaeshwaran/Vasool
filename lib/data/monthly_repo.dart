import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../calc.dart';
import '../models/monthly_loan.dart';
import 'repo.dart';

/// Data access for the Monthly scheme.
/// Stored at users/{uid}/monthly/{id} (+ a payments sub-collection);
/// its own ID counter starts at 1.
class MonthlyRepo {
  MonthlyRepo._();
  static final MonthlyRepo i = MonthlyRepo._();

  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _user =>
      _db.collection('users').doc(Repo.i.uid);
  CollectionReference<Map<String, dynamic>> get _col =>
      _user.collection('monthly');

  Stream<List<MonthlyLoan>> loans() => _col
      .orderBy('id')
      .snapshots()
      .map((s) => s.docs.map((d) => MonthlyLoan.fromMap(d.data())).toList());

  Stream<MonthlyLoan?> loan(int id) => _col
      .doc('$id')
      .snapshots()
      .map((d) => d.exists ? MonthlyLoan.fromMap(d.data()!) : null);

  /// Payments of one entry, oldest first.
  Stream<List<MonthlyPayment>> payments(int id) => _col
      .doc('$id')
      .collection('payments')
      .orderBy('date')
      .snapshots()
      .map((s) =>
          s.docs.map((d) => MonthlyPayment.fromDoc(d.id, d.data())).toList());

  /// Creates a monthly entry with the next ID (1, 2, 3, ...). Returns the ID.
  /// balance starts equal to the total amount.
  /// Requires a live server connection (transaction); throws TimeoutException
  /// after 8 s if offline so the calling screen can show a friendly message.
  Future<int> add({
    required String name,
    required double principal,
    required DateTime start,
    required int rate,
    String surety = '',
  }) {
    return _db.runTransaction<int>((tx) async {
      final counter = _user.collection('meta').doc('monthlyCounter');
      final snap = await tx.get(counter);
      final last = (snap.data()?['lastMonthlyId'] as num?)?.toInt() ?? 0;
      final next = last + 1;
      tx.set(counter, {'lastMonthlyId': next});
      final m = MonthlyLoan(
        id: next,
        name: name,
        surety: surety,
        principal: principal,
        start: start,
        rate: rate,
        interest: Calc.monthlyInterest(principal, rate),
        balance: principal,
      );
      tx.set(_col.doc('$next'), m.toMap());
      return next;
    }).timeout(const Duration(seconds: 8));
  }

  /// Edits name / amount / start date / balance. மாத வட்டி is recalculated;
  /// payments already recorded are kept as they are.
  Future<void> update({
    required int id,
    required String name,
    required double principal,
    required DateTime start,
    required int rate,
    required double balance,
    String surety = '',
  }) {
    return _col.doc('$id').update({
      'name': name,
      'surety': surety,
      'principal': principal,
      'start': Timestamp.fromDate(start),
      'rate': rate,
      'interest': Calc.monthlyInterest(principal, rate),
      'balance': balance,
    });
  }

  /// Closes the entry: only balance becomes 0.
  /// Total amount, monthly interest, payments and collected total are kept.
  Future<void> finishAmount(int id) {
    return _col.doc('$id').update({
      'balance': 0,
    });
  }

  /// One-time migration: writes balance (= total amount) into every entry
  /// that does not have the field yet. Safe to run repeatedly.
  /// Remove the call from MonthlyListScreen once it has run on your device.
  Future<void> backfillBalance() async {
    final snap = await _col.get();
    final missing =
        snap.docs.where((d) => !d.data().containsKey('balance')).toList();
    for (var i = 0; i < missing.length; i += 400) {
      final batch = _db.batch();
      for (final d in missing.skip(i).take(400)) {
        final p = (d.data()['principal'] as num?)?.toDouble() ?? 0;
        batch.update(d.reference, {'balance': p});
      }
      unawaited(batch.commit().catchError((Object e) {
        debugPrint('backfillBalance failed: $e');
      }));
    }
  }

  /// Records an interest payment, adds it to the entry's collected total
  /// via FieldValue.increment so two devices paying simultaneously stay safe.
  /// Balance is not touched (only Finish Amount sets it to 0).
  ///
  /// WORKS OFFLINE: uses a write batch (not a transaction) and does NOT wait
  /// for server acknowledgement. The local cache is updated immediately, so
  /// the screen refreshes at once; the write syncs when back online.
  Future<void> addPayment(int id, DateTime date, double amount) async {
    final dRef = _col.doc('$id');
    final pRef = dRef.collection('payments').doc(); // ID is generated locally

    final batch = _db.batch();
    batch.set(pRef, {'date': Timestamp.fromDate(date), 'amount': amount});
    batch.update(dRef, {'collected': FieldValue.increment(amount)});

    // Not awaited: offline, commit() only completes after server ack.
    unawaited(batch.commit().catchError((Object e) {
      debugPrint('addPayment sync failed: $e');
    }));
  }

  /// Deletes one payment and takes it off the collected total.
  ///
  /// WORKS OFFLINE: the amount is read from the local cache (the payment list
  /// is already cached because the screen streams it), then a batch is queued.
  Future<void> deletePayment(int id, String paymentId) async {
    final dRef = _col.doc('$id');
    final pRef = dRef.collection('payments').doc(paymentId);

    double amount;
    try {
      final pSnap = await pRef.get(const GetOptions(source: Source.cache));
      if (!pSnap.exists) return;
      amount = (pSnap.data()!['amount'] as num).toDouble();
    } catch (_) {
      return; // not in cache -> nothing to delete locally
    }

    final batch = _db.batch();
    batch.delete(pRef);
    // The UI clamps display to 0, so a negative edge case is harmless.
    batch.update(dRef, {'collected': FieldValue.increment(-amount)});

    unawaited(batch.commit().catchError((Object e) {
      debugPrint('deletePayment sync failed: $e');
    }));
  }

  /// Permanently deletes an entry AND all of its payments.
  Future<void> delete(int id) async {
    final dRef = _col.doc('$id');
    final pays = await dRef.collection('payments').get();
    for (var i = 0; i < pays.docs.length; i += 400) {
      final batch = _db.batch();
      for (final p in pays.docs.skip(i).take(400)) {
        batch.delete(p.reference);
      }
      await batch.commit();
    }
    await dRef.delete();
  }
}