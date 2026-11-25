import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../data/monthly_repo.dart';
import '../models/monthly_loan.dart';
import '../strings.dart';
import 'home_screen.dart' show money;

/// Monthly reports: overall totals + month-wise list of new entries.
class MonthlyReportsScreen extends StatefulWidget {
  const MonthlyReportsScreen({super.key});

  @override
  State<MonthlyReportsScreen> createState() => _MonthlyReportsScreenState();
}

class _MonthlyReportsScreenState extends State<MonthlyReportsScreen> {
  late final Stream<List<MonthlyLoan>> _stream = MonthlyRepo.i.loans();
  late DateTime _month;

  // payments of every person, loaded once and re-loaded only when
  // the data changes (so switching months is instant)
  Future<Map<int, List<MonthlyPayment>>>? _paysFuture;
  String _paysKey = '';

  Future<Map<int, List<MonthlyPayment>>> _loadPays(
      List<MonthlyLoan> list) async {
    final res = await Future.wait(
        list.map((l) => MonthlyRepo.i.payments(l.id).first));
    return {for (var i = 0; i < list.length; i++) list[i].id: res[i]};
  }

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month); // current month by default
  }

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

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
    if (picked != null) setState(() => _month = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports (Monthly)',
            style: TextStyle(fontWeight: FontWeight.normal)),
      ),
      body: StreamBuilder<List<MonthlyLoan>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snap.data!;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _banner(list),
                  const SizedBox(height: 20),
                  _monthBar(),
                  const SizedBox(height: 12),
                  _monthSection(list),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ---- totals banner (same style as Daily reports) ----
  Widget _banner(List<MonthlyLoan> list) {
    double sum(double Function(MonthlyLoan) f) =>
        list.fold(0.0, (a, l) => a + f(l));
    final tiles = <(String, String)>[
      (S.totalAmount, money.format(sum((l) => l.principal))),
      (S.totalInterest, money.format(sum((l) => l.collected))),
      (S.totalPersons, '${list.length}'),
    ];
    const gap = 12.0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: [Colors.green.shade700, Colors.green.shade400]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            _Tile(tiles[i].$1, tiles[i].$2),
            if (i < tiles.length - 1) const SizedBox(height: gap),
          ],
        ],
      ),
    );
  }

  // ---- month picker bar ----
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

  // ---- loads the payments, then shows the month table ----
  Widget _monthSection(List<MonthlyLoan> list) {
    final key = list.map((l) => '${l.id}:${l.collected}').join(',');
    if (key != _paysKey) {
      _paysKey = key;
      _paysFuture = _loadPays(list);
    }
    return FutureBuilder<Map<int, List<MonthlyPayment>>>(
      future: _paysFuture,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('${snap.error}')),
          );
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _monthTable(list, snap.data!);
      },
    );
  }

  // ---- persons who made a payment in the chosen month ----
  Widget _monthTable(
      List<MonthlyLoan> all, Map<int, List<MonthlyPayment>> pays) {
    final rows = all
        .where((l) => (pays[l.id] ?? const <MonthlyPayment>[]).any((p) =>
            p.date.year == _month.year && p.date.month == _month.month))
        .toList();

    if (rows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text('No payments this month')),
      );
    }

    final sumP = rows.fold(0.0, (a, l) => a + l.principal);
    final sumI = rows.fold(0.0, (a, l) => a + l.interest);

    return Table(
      border: TableBorder.all(color: Colors.grey.shade400),
      // header may be two lines tall: keep every cell vertically centred
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FlexColumnWidth(1.6), // name
        1: FlexColumnWidth(1.2), // total amount
        2: FlexColumnWidth(1), // interest
      },
      children: [
        _tr(const [S.name, S.total, S.interest],
            bold: true,
            header: true,
            bg: Colors.green.shade900,
            fg: Colors.white),
        for (final l in rows)
          _tr([l.name, money.format(l.principal), money.format(l.interest)]),
        _tr([S.total, money.format(sumP), money.format(sumI)],
            bold: true, bg: Colors.green.shade900, fg: Colors.white),
      ],
    );
  }

  TableRow _tr(List<String> c,
      {bool bold = false, bool header = false, Color? bg, Color? fg}) {
    final style =
        TextStyle(fontWeight: bold ? FontWeight.bold : null, color: fg);

    // name column: header centred, data left as before
    Widget nameCell(String t) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Text(t,
              textAlign: header ? TextAlign.center : TextAlign.start,
              style: style),
        );

    // amount columns: header centred, data right as before.
    // never split inside a word; the header breaks only at the space
    // (மொத்த / தொகை), shrink only if a single word is still too wide
    Widget amountCell(String t) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: header ? Alignment.center : Alignment.centerRight,
            child: Text(
              bold ? t.replaceAll(' ', '\n') : t,
              textAlign: header ? TextAlign.center : TextAlign.right,
              style: style,
            ),
          ),
        );

    return TableRow(
      decoration: BoxDecoration(color: bg),
      children: [
        nameCell(c[0]),
        amountCell(c[1]),
        amountCell(c[2]),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final String label, value;
  const _Tile(this.label, this.value);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text('$label :',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ),
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      );
}