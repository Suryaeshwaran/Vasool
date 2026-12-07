import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/intl.dart';
import '../calc.dart';
import '../models/debtor.dart';

class Repo {
  Repo._();
  static final Repo i = Repo._();

  final _db = FirebaseFirestore.instance;

  /// Only these Google accounts may use the app.
  /// To allow another Gmail, add it here AND in the Firestore rules.
  static const allowedEmails = ['suryaeshwaran@gmail.com','senthilvanthan@gmail.com'];

  static bool isAllowed(User? u) =>
      u != null &&
      !u.isAnonymous &&
      allowedEmails.contains(u.email?.toLowerCase());

  String get uid => FirebaseAuth.instance.currentUser!.uid;

  Stream<User?> get authChanges => FirebaseAuth.instance.authStateChanges();

  bool _googleReady = false;

  /// Native Google sign-in. Returns null on success, or an error message.
  Future<String?> signInWithGoogle() async {
    final auth = FirebaseAuth.instance;
    try {
      final g = GoogleSignIn.instance;
      if (!_googleReady) {
        await g.initialize();
        _googleReady = true;
      }
      final account = await g.authenticate(); // native account picker
      final idToken = account.authentication.idToken;
      if (idToken == null) return 'Google did not return an ID token.';
      final cred = await auth.signInWithCredential(
          GoogleAuthProvider.credential(idToken: idToken));
      final email = cred.user?.email?.toLowerCase();
      if (!allowedEmails.contains(email)) {
        await signOut();
        return 'This Google account ($email) is not allowed.';
      }
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      return 'Google sign-in failed: ${e.code.name}';
    } on FirebaseAuthException catch (e) {
      return e.message ?? e.code;
    } catch (e) {
      return '$e';
    }
  }

  Future<void> signOut() async {
    try {
      if (_googleReady) await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await FirebaseAuth.instance.signOut();
  }

  DocumentReference<Map<String, dynamic>> get _user =>
      _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> get _debtors =>
      _user.collection('debtors');

  static String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Stream<List<Debtor>> debtors() => _debtors
      .orderBy('id')
      .snapshots()
      .map((s) => s.docs.map((d) => Debtor.fromMap(d.data())).toList());

  Stream<Debtor?> debtor(int id) => _debtors
      .doc('$id')
      .snapshots()
      .map((d) => d.exists ? Debtor.fromMap(d.data()!) : null);

  /// date key (yyyy-MM-dd) -> amount
  Stream<Map<String, double>> payments(int id) => _debtors
      .doc('$id')
      .collection('payments')
      .snapshots()
      .map((s) => {
            for (final d in s.docs) d.id: (d.data()['amount'] as num).toDouble()
          });

  /// Live payments dated [from]..[to] (inclusive), per debtor id.
  /// Payment documents are keyed yyyy-MM-dd, so each debtor is queried by
  /// document-ID range: only that week's few documents are read, and no extra
  /// Firestore index or rule is needed. Updates immediately when a payment is
  /// saved on the details screen (also offline). Emits once every debtor has
  /// reported at least once.
  Stream<Map<int, double>> paidPerDebtor(
      List<int> ids, DateTime from, DateTime to) {
    late final StreamController<Map<int, double>> ctl;
    final subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    final totals = <int, double>{};
    ctl = StreamController<Map<int, double>>(
      onListen: () {
        if (ids.isEmpty) {
          ctl.add(<int, double>{});
          return;
        }
        for (final id in ids) {
          subs.add(_debtors
              .doc('$id')
              .collection('payments')
              .where(FieldPath.documentId,
                  isGreaterThanOrEqualTo: dayKey(from))
              .where(FieldPath.documentId, isLessThanOrEqualTo: dayKey(to))
              .snapshots()
              .listen((s) {
            totals[id] = s.docs.fold(
                0.0, (a, d) => a + (d.data()['amount'] as num).toDouble());
            if (totals.length == ids.length) ctl.add(Map.of(totals));
          }, onError: ctl.addError));
        }
      },
      onCancel: () async {
        for (final sub in subs) {
          await sub.cancel();
        }
      },
    );
    return ctl.stream;
  }

  /// Live total of payments dated [from]..[to] for the given debtors
  /// (used by the Weekly Profit table on Home).
  Stream<double> paidBetween(List<int> ids, DateTime from, DateTime to) =>
      paidPerDebtor(ids, from, to)
          .map((m) => m.values.fold(0.0, (a, b) => a + b));

  /// Company name shown at the top of the Home screen.
  /// Stored at users/{uid}/meta/company  ->  { name: '...' }
  static const defaultCompany = 'Vasool FinCorp Ltd';

  Stream<String> company() =>
      _user.collection('meta').doc('company').snapshots().map((d) {
        final n = (d.data()?['name'] as String?)?.trim() ?? '';
        return n.isEmpty ? defaultCompany : n;
      });

  Future<void> setCompany(String name) {
    final n = name.trim();
    return _user
        .collection('meta')
        .doc('company')
        .set({'name': n.isEmpty ? defaultCompany : n});
  }

  /// முதலீட்டுத் தொகை (investment), keyed in by the user on the Dashboard.
  Stream<double> capital() => _user
      .collection('meta')
      .doc('capital')
      .snapshots()
      .map((d) => (d.data()?['amount'] as num?)?.toDouble() ?? 0);

  Future<void> setCapital(double amount) =>
      _user.collection('meta').doc('capital').set({'amount': amount});

  /// Counters (last used IDs). Next new ID = value + 1.
  /// Read straight from the server (a cached snapshot can be empty).
  Future<List<int>> loadCounters() async {
    final meta = _user.collection('meta');
    Future<DocumentSnapshot<Map<String, dynamic>>> get(String doc) async {
      try {
        return await meta
            .doc(doc)
            .get(const GetOptions(source: Source.server));
      } catch (_) {
        return meta.doc(doc).get(); // offline: fall back to cache
      }
    }

    final r = await Future.wait([get('counter'), get('monthlyCounter')]);
    return [
      (r[0].data()?['lastDebtorId'] as num?)?.toInt() ?? 100,
      (r[1].data()?['lastMonthlyId'] as num?)?.toInt() ?? 0,
    ];
  }

  /// Writes only the counters that are passed (null = leave unchanged).
  Future<void> setCounters({int? daily, int? monthly}) {
    final meta = _user.collection('meta');
    final batch = _db.batch();
    if (daily != null) {
      batch.set(meta.doc('counter'), {'lastDebtorId': daily});
    }
    if (monthly != null) {
      batch.set(meta.doc('monthlyCounter'), {'lastMonthlyId': monthly});
    }
    return batch.commit();
  }

  /// Creates a debtor with the next ID (101, 102, ...). Returns the new ID.
  /// Requires a live server connection (transaction); throws TimeoutException
  /// after 8 s if offline so the calling screen can show a friendly message.
  Future<int> add({
    required String name,
    required double principal,
    required double brokerage,
    required DateTime start,
    required DateTime end,
    String note = '',
    String surety = '',
  }) {
    return _db.runTransaction<int>((tx) async {
      final counter = _user.collection('meta').doc('counter');
      final snap = await tx.get(counter);
      final last = (snap.data()?['lastDebtorId'] as num?)?.toInt() ?? 100;
      final next = last + 1;
      tx.set(counter, {'lastDebtorId': next});
      final d = Debtor(
        id: next,
        name: name,
        principal: principal,
        start: start,
        end: end,
        brokerage: brokerage,
        interest: Calc.interest(principal),
        note: note,
        surety: surety,
      );
      tx.set(_debtors.doc('$next'), d.toMap());
      return next;
    }).timeout(const Duration(seconds: 8));
  }

  /// Sets the received amount for one date (0 removes it) and keeps the
  /// debtor's running total in sync via FieldValue.increment.
  ///
  /// WORKS OFFLINE: uses a write batch (not a transaction) and does NOT wait
  /// for server acknowledgement. Firestore applies the write to the local
  /// cache immediately, so the StreamBuilders refresh at once, and the write
  /// syncs automatically when the connection returns.
  Future<void> setPayment(int id, DateTime date, double amount) async {
    final dRef = _debtors.doc('$id');
    final pRef = dRef.collection('payments').doc(dayKey(date));

    // Previous amount: read from the local cache only (never blocks offline).
    // If the doc isn't cached / doesn't exist, treat it as 0.
    var old = 0.0;
    try {
      final pSnap = await pRef.get(const GetOptions(source: Source.cache));
      old = (pSnap.data()?['amount'] as num?)?.toDouble() ?? 0;
    } catch (_) {}

    final delta = amount - old; // positive = more paid, negative = less/removed

    final batch = _db.batch();
    if (amount == 0) {
      batch.delete(pRef);
    } else {
      batch.set(pRef, {'date': Timestamp.fromDate(date), 'amount': amount});
    }
    // FieldValue.increment is safe for concurrent writes from two devices
    // and works offline.
    batch.update(dRef, {'received': FieldValue.increment(delta)});

    // Do NOT await commit(): offline it only completes after the server
    // acknowledges. Local cache is already updated. Log sync errors only.
    unawaited(batch.commit().catchError((Object e) {
      debugPrint('setPayment sync failed: $e');
    }));
  }

  /// A payment is shown in the table only for dates AFTER the start date
  /// up to and including the end date.
  static bool _inRange(String key, DateTime start, DateTime end) =>
      key.compareTo(dayKey(start)) > 0 && key.compareTo(dayKey(end)) <= 0;

  /// How many saved payments would fall outside the new date range.
  Future<int> countPaymentsOutside(
      int id, DateTime start, DateTime end) async {
    final pays = await _debtors.doc('$id').collection('payments').get();
    return pays.docs.where((p) => !_inRange(p.id, start, end)).length;
  }

  /// Edits a debtor. Interest is recalculated; payments outside the new
  /// date range are deleted; the received total is recomputed.
  Future<void> update({
    required int id,
    required String name,
    required double principal,
    required double brokerage,
    required DateTime start,
    required DateTime end,
    String note = '',
    String surety = '',
  }) async {
    final dRef = _debtors.doc('$id');
    final pays = await dRef.collection('payments').get();
    final batch = _db.batch();
    var received = 0.0;
    for (final p in pays.docs) {
      if (_inRange(p.id, start, end)) {
        received += (p.data()['amount'] as num).toDouble();
      } else {
        batch.delete(p.reference);
      }
    }
    batch.update(dRef, {
      'name': name,
      'principal': principal,
      'brokerage': brokerage,
      'start': Timestamp.fromDate(start),
      'end': Timestamp.fromDate(end),
      'interest': Calc.interest(principal),
      'received': received,
      'note': note,
      'surety': surety,
    });
    await batch.commit();
  }

  /// Permanently deletes a debtor AND all of their payments.
  /// (Firestore does not delete sub-collections automatically.)
  Future<void> delete(int id) async {
    final dRef = _debtors.doc('$id');
    final pays = await dRef.collection('payments').get();
    // delete payments in chunks (a batch allows max 500 operations)
    for (var i = 0; i < pays.docs.length; i += 400) {
      final batch = _db.batch();
      for (final p in pays.docs.skip(i).take(400)) {
        batch.delete(p.reference);
      }
      await batch.commit();
    }
    await dRef.delete();
  }

  // ---------------------------------------------------------------------------
  // DEBUG-ONLY: run once after migrating existing data to sync the counters
  // with the highest ID already in each collection.
  //
  // How to run (debug build only):
  //   1. Add a temporary button/gesture in any screen, e.g. in home_screen.dart:
  //        if (kDebugMode)
  //          TextButton(
  //            onPressed: Repo.i.debugSyncCounters,
  //            child: const Text('Sync counters'),
  //          ),
  //   2. Tap it once while online.  Remove the button afterwards.
  // ---------------------------------------------------------------------------
  Future<void> debugSyncCounters() async {
    assert(() {
      debugPrint('debugSyncCounters: starting…');
      return true;
    }());
    if (!kDebugMode) return;

    // Find max debtor id
    final debtorSnap = await _debtors.get();
    int maxDebtorId = 100;
    for (final d in debtorSnap.docs) {
      final id = (d.data()['id'] as num?)?.toInt() ?? 0;
      if (id > maxDebtorId) maxDebtorId = id;
    }

    // Find max monthly id
    final monthlySnap = await _user.collection('monthly').get();
    int maxMonthlyId = 0;
    for (final d in monthlySnap.docs) {
      final id = (d.data()['id'] as num?)?.toInt() ?? 0;
      if (id > maxMonthlyId) maxMonthlyId = id;
    }

    await setCounters(daily: maxDebtorId, monthly: maxMonthlyId);
    debugPrint(
        'debugSyncCounters: done — lastDebtorId=$maxDebtorId, lastMonthlyId=$maxMonthlyId');
  }
}