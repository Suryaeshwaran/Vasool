import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../data/monthly_repo.dart';
import '../data/repo.dart';
import '../strings.dart';
import 'home_screen.dart' show money;

/// Statement: Daily-DL + Monthly totals for a chosen month.
class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key});

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  late DateTime _month;
  bool _loading = true;
  String? _error;
  int _req = 0; // ignores results of an older month if the user switched fast

  // totals for the selected month
  double _dP = 0, _dI = 0, _mP = 0, _mI = 0;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month); // current month by default
    _load();
  }

  void _setMonth(DateTime m) {
    setState(() => _month = DateTime(m.year, m.month));
    _load();
  }

  void _shift(int delta) =>
      _setMonth(DateTime(_month.year, _month.month + delta));

  Future<void> _pickMonth() async {
    var year = _month.year;
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setD(() => year--)),
              Text('$year',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setD(() => year++)),
            ],
          ),
          content: SizedBox(
            width: 300,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var m = 1; m <= 12; m++)
                  ChoiceChip(
                    label: Text(DateFormat.MMM().format(DateTime(2000, m))),
                    selected: year == _month.year && m == _month.month,
                    onSelected: (_) => Navigator.pop(ctx, DateTime(year, m)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null) _setMonth(picked);
  }

  Future<void> _load() async {
    final req = ++_req;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final from = DateTime(_month.year, _month.month);
      final to = DateTime(_month.year, _month.month + 1);
      bool inRange(DateTime t) => !t.isBefore(from) && t.isBefore(to);

      // Daily-DL: entries whose start date is in the month
      final daily = await Repo.i.debtors().first;
      final dRows = daily.where((d) => inRange(d.start)).toList();

      // Monthly: persons who made a payment in the month
      final loans = await MonthlyRepo.i.loans().first;
      final pays = await Future.wait(
          loans.map((l) => MonthlyRepo.i.payments(l.id).first));
      final mRows = <dynamic>[
        for (var i = 0; i < loans.length; i++)
          if (pays[i].any((p) => inRange(p.date))) loans[i],
      ];

      if (!mounted || req != _req) return;
      setState(() {
        _dP = dRows.fold(0.0, (a, d) => a + d.principal);
        _dI = dRows.fold(0.0, (a, d) => a + d.interest);
        _mP = mRows.fold(0.0, (a, l) => a + l.principal);
        _mI = mRows.fold(0.0, (a, l) => a + l.interest);
        _loading = false;
      });
    } catch (e) {
      if (!mounted || req != _req) return;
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
              _monthBar(),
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
              else if (_error == null)
                _table(),
            ],
          ),
        ),
      ),
    );
  }

  // ---- month picker bar (centre), same look as the Reports screens ----
  Widget _monthBar() => Card(
        child: Row(
          children: [
            IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Previous month',
                onPressed: () => _shift(-1)),
            Expanded(
              child: InkWell(
                onTap: _pickMonth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.calendar_month,
                          size: 20, color: Colors.green.shade700),
                      const SizedBox(width: 8),
                      Text(DateFormat('MMMM yyyy').format(_month),
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Next month',
                onPressed: () => _shift(1)),
          ],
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
        _tr(const ['', S.total, S.interest],
            header: true,
            bold: true,
            bg: Colors.green.shade900,
            fg: Colors.white),
        _tr(['Daily-DL', money.format(_dP), money.format(_dI)]),
        _tr(['Monthly', money.format(_mP), money.format(_mI)]),
        _tr([S.total, money.format(totP), money.format(totI)],
            bold: true, bg: Colors.green.shade900, fg: Colors.white),
      ],
    );
  }

  TableRow _tr(List<String> c,
      {bool bold = false, bool header = false, Color? bg, Color? fg}) {
    Widget cell(String t, {bool right = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Text(
            t,
            // header row is centred; data / footer keep left / right
            textAlign: header
                ? TextAlign.center
                : (right ? TextAlign.right : TextAlign.left),
            style: TextStyle(
                fontWeight: bold ? FontWeight.bold : null, color: fg),
          ),
        );
    return TableRow(
      decoration: BoxDecoration(color: bg),
      children: [cell(c[0]), cell(c[1], right: true), cell(c[2], right: true)],
    );
  }
}