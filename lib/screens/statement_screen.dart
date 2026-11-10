import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../data/monthly_repo.dart';
import '../data/repo.dart';
import '../strings.dart';
import 'home_screen.dart' show money;

/// Statement: Daily-DL + Monthly totals for a chosen date period.
class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key});

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  static final _fmt = DateFormat('dd-MM-yyyy');

  DateTime? _start;
  DateTime? _end;
  bool _loading = false;
  String? _error;

  // result of the last "Show"
  double _dP = 0, _dI = 0, _mP = 0, _mI = 0;
  bool _shown = false;

  Future<void> _pick(bool isStart) async {
    final now = DateTime.now();
    final initial = (isStart ? _start : _end) ?? now;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d == null) return;
    setState(() {
      if (isStart) {
        _start = d;
      } else {
        _end = d;
      }
      _shown = false;
    });
  }

  Future<void> _show() async {
    if (_start == null || _end == null) {
      setState(() => _error = 'Select Start date and End date');
      return;
    }
    if (_end!.isBefore(_start!)) {
      setState(() => _error = 'End date must be on or after Start date');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // inclusive of both dates
      final from = DateTime(_start!.year, _start!.month, _start!.day);
      final to = DateTime(_end!.year, _end!.month, _end!.day + 1);
      bool inRange(DateTime t) => !t.isBefore(from) && t.isBefore(to);

      // Daily-DL: entries whose start date is in the period
      final daily = await Repo.i.debtors().first;
      final dRows = daily.where((d) => inRange(d.start)).toList();

      // Monthly: persons who made a payment in the period
      final loans = await MonthlyRepo.i.loans().first;
      final pays = await Future.wait(
          loans.map((l) => MonthlyRepo.i.payments(l.id).first));
      final mRows = <dynamic>[
        for (var i = 0; i < loans.length; i++)
          if (pays[i].any((p) => inRange(p.date))) loans[i],
      ];

      if (!mounted) return;
      setState(() {
        _dP = dRows.fold(0.0, (a, d) => a + d.principal);
        _dI = dRows.fold(0.0, (a, d) => a + d.interest);
        _mP = mRows.fold(0.0, (a, l) => a + l.principal);
        _mI = mRows.fold(0.0, (a, l) => a + l.interest);
        _shown = true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Statement')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _dateBar(),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _loading ? null : _show,
                  child: const Text('Show'),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!,
                      style: const TextStyle(color: Colors.red)),
                ),
              const SizedBox(height: 16),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_shown)
                _table(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dateBar() => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              _dateRow('Start date :', _start, () => _pick(true)),
              const Divider(height: 16),
              _dateRow('End date :', _end, () => _pick(false)),
            ],
          ),
        ),
      );

  Widget _dateRow(String label, DateTime? v, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(Icons.calendar_month,
                  size: 20, color: Colors.green.shade700),
              const SizedBox(width: 8),
              Expanded(
                child: Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              Text(v == null ? 'Select' : _fmt.format(v),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );

  Widget _table() {
    final totP = _dP + _mP;
    final totI = _dI + _mI;
    return Table(
      border: TableBorder.all(color: Colors.grey.shade400),
      columnWidths: const {
        0: FlexColumnWidth(1.2),
        1: FlexColumnWidth(1.2),
        2: FlexColumnWidth(1),
      },
      children: [
        _tr(const ['', S.totalAmount, S.interest],
            bold: true, bg: Colors.green.shade100),
        _tr(['Daily-DL', money.format(_dP), money.format(_dI)]),
        _tr(['Monthly', money.format(_mP), money.format(_mI)]),
        _tr(['மொத்தம்', money.format(totP), money.format(totI)],
            bold: true, bg: Colors.green.shade50),
        _tr(['ஆக மொத்தம்', money.format(totP + totI), ''],
            bold: true, bg: Colors.green.shade100),
      ],
    );
  }

  TableRow _tr(List<String> c, {bool bold = false, Color? bg}) {
    Widget cell(String t, {bool right = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Text(
            t,
            textAlign: right ? TextAlign.right : TextAlign.left,
            style: TextStyle(fontWeight: bold ? FontWeight.bold : null),
          ),
        );
    return TableRow(
      decoration: BoxDecoration(color: bg),
      children: [cell(c[0]), cell(c[1], right: true), cell(c[2], right: true)],
    );
  }
}