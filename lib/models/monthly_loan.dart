import 'package:cloud_firestore/cloud_firestore.dart';

/// Same day next month; clamps to the last day (31 Jan -> 28/29 Feb).
DateTime addOneMonth(DateTime d) {
  final y = d.month == 12 ? d.year + 1 : d.year;
  final m = d.month == 12 ? 1 : d.month + 1;
  final lastDay = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day > lastDay ? lastDay : d.day);
}

/// One Monthly-scheme entry (separate from the Daily debtors).
class MonthlyLoan {
  final int id;
  final String name;
  final String surety; // ஜாமீன் (optional)
  final double principal;
  final DateTime start;
  final int rate; // வட்டி % per month: 3, 4, 5 or 6
  final double interest; // மாத வட்டி (P x rate%)
  final double collected; // மொத்த வட்டி = sum of payments made
  final double balance; // நிலுவை தொகை: stored in ../monthly/ID/balance

  const MonthlyLoan({
    required this.id,
    required this.name,
    required this.principal,
    required this.start,
    required this.interest,
    required this.balance,
    this.surety = '',
    this.rate = 3,
    this.collected = 0,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'surety': surety,
        'principal': principal,
        'start': Timestamp.fromDate(start),
        'rate': rate,
        'interest': interest,
        'collected': collected,
        'balance': balance,
      };

  factory MonthlyLoan.fromMap(Map<String, dynamic> m) {
    final principal = (m['principal'] as num).toDouble();
    return MonthlyLoan(
      id: (m['id'] as num).toInt(),
      name: m['name'] as String,
      // entries saved before ஜாமீன் existed have no surety
      surety: (m['surety'] as String?) ?? '',
      principal: principal,
      start: (m['start'] as Timestamp).toDate(),
      // entries saved before the combo existed were all 3%
      rate: (m['rate'] as num?)?.toInt() ?? 3,
      interest: (m['interest'] as num).toDouble(),
      collected: (m['collected'] as num?)?.toDouble() ?? 0,
      // entries saved before balance existed: fall back to the total amount
      // (MonthlyRepo.backfillBalance() writes it into the database)
      balance: (m['balance'] as num?)?.toDouble() ?? principal,
    );
  }
}

/// One interest payment of a Monthly entry.
class MonthlyPayment {
  final String id; // Firestore document id
  final DateTime date;
  final double amount;

  const MonthlyPayment(
      {required this.id, required this.date, required this.amount});

  factory MonthlyPayment.fromDoc(String id, Map<String, dynamic> m) =>
      MonthlyPayment(
        id: id,
        date: (m['date'] as Timestamp).toDate(),
        amount: (m['amount'] as num).toDouble(),
      );
}