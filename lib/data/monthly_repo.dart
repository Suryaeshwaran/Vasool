import 'package:cloud_firestore/cloud_firestore.dart';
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

  static double _r(double v) => (v * 100).roundToDouble() / 100;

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
      );
      tx.set(_col.doc('$next'), m.toMap());
      return next;
    });
  }

  /// Edits name / amount / start date. மாத வட்டி is recalculated;
  /// payments already recorded are kept as they are.
  Future<void> update({
    required int id,
    required String name,
    required double principal,
    required DateTime start,
    required int rate,
    String surety = '',
  }) {
    return _col.doc('$id').update({
      'name': name,
      'surety': surety,
      'principal': principal,
      'start': Timestamp.fromDate(start),
      'rate': rate,
      'interest': Calc.monthlyInterest(principal, rate),
    });
  }

  /// Closes the entry: total amount (principal) and monthly interest become 0.
  /// Payments and the collected total are kept as history.
  Future<void> finishAmount(int id) {
    return _col.doc('$id').update({
      'principal': 0,
      'interest': 0,
    });
  }

  /// Records an interest payment and adds it to the entry's collected total.
  Future<void> addPayment(int id, DateTime date, double amount) {
    return _db.runTransaction((tx) async {
      final dRef = _col.doc('$id');
      final pRef = dRef.collection('payments').doc();
      final dSnap = await tx.get(dRef);
      final collected = (dSnap.data()?['collected'] as num?)?.toDouble() ?? 0;
      tx.set(pRef, {'date': Timestamp.fromDate(date), 'amount': amount});
      tx.update(dRef, {'collected': _r(collected + amount)});
    });
  }

  /// Deletes one payment and takes it off the collected total.
  Future<void> deletePayment(int id, String paymentId) {
    return _db.runTransaction((tx) async {
      final dRef = _col.doc('$id');
      final pRef = dRef.collection('payments').doc(paymentId);
      final pSnap = await tx.get(pRef);
      final dSnap = await tx.get(dRef);
      if (!pSnap.exists) return;
      final amount = (pSnap.data()!['amount'] as num).toDouble();
      final collected = (dSnap.data()?['collected'] as num?)?.toDouble() ?? 0;
      final left = _r(collected - amount);
      tx.delete(pRef);
      tx.update(dRef, {'collected': left < 0 ? 0 : left});
    });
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