import 'package:cloud_firestore/cloud_firestore.dart';
import '../calc.dart';

class Debtor {
  final int id;
  final String name;
  final double principal;
  final DateTime start;
  final DateTime end;
  final double brokerage;
  final double interest;
  final double received;
  final String note; // குறிப்பு (optional)
  final String surety; // ஜாமீன் (optional)

  const Debtor({
    required this.id,
    required this.name,
    required this.principal,
    required this.start,
    required this.end,
    required this.brokerage,
    required this.interest,
    this.received = 0,
    this.note = '',
    this.surety = '',
  });

  double get totalDue => Calc.totalDue(principal);
  double get balance => Calc.balance(principal, received);

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'principal': principal,
        'start': Timestamp.fromDate(start),
        'end': Timestamp.fromDate(end),
        'brokerage': brokerage,
        'interest': interest,
        'received': received,
        'note': note,
        'surety': surety,
      };

  factory Debtor.fromMap(Map<String, dynamic> m) => Debtor(
        id: (m['id'] as num).toInt(),
        name: m['name'] as String,
        principal: (m['principal'] as num).toDouble(),
        start: (m['start'] as Timestamp).toDate(),
        end: (m['end'] as Timestamp).toDate(),
        brokerage: (m['brokerage'] as num).toDouble(),
        interest: (m['interest'] as num).toDouble(),
        received: (m['received'] as num).toDouble(),
        // entries saved before குறிப்பு existed have no note
        note: (m['note'] as String?) ?? '',
        // entries saved before ஜாமீன் existed have no surety
        surety: (m['surety'] as String?) ?? '',
      );
}