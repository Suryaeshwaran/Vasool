import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../data/repo.dart';
import '../models/debtor.dart';
import '../strings.dart';
import 'home_screen.dart' show money;

/// Daily reports: overall totals + month-wise list of new entries.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late final Stream<List<Debtor>> _stream = Repo.i.debtors();
  late DateTime _month;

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
        title: const Text('Reports'),
      ),
      body: StreamBuilder<List<Debtor>>(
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
                  _monthTable(list),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ---- totals banner (moved from Home, same style) ----
  Widget _banner(List<Debtor> list) {
    double sum(double Function(Debtor) f) =>
        list.fold(0.0, (a, d) => a + f(d));
    final tiles = <(String, String)>[
      // Total Amount: principal of debtors with a pending balance only
      // (debtors whose balance is 0 are ignored)
      (S.totalAmount,
          money.format(sum((d) => d.balance > 0 ? d.principal : 0.0))),
      //(S.received, money.format(sum((d) => d.received))),
      (S.balance, money.format(sum((d) => d.balance))),
      (S.interest, money.format(sum((d) => d.interest))),
      (S.brokerage, money.format(sum((d) => d.brokerage))),
      (S.totalPersons, '${list.length}'),
      (S.pendingPersons, '${list.where((d) => d.balance > 0).length}'),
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

  // ---- entries whose start date is in the chosen month ----
  Widget _monthTable(List<Debtor> all) {
    final rows = all
        .where((d) =>
            d.start.year == _month.year && d.start.month == _month.month)
        .toList();

    if (rows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text('No entries this month')),
      );
    }

    final sumP = rows.fold(0.0, (a, d) => a + d.principal);
    final sumI = rows.fold(0.0, (a, d) => a + d.interest);

    return Table(
      border: TableBorder.all(color: Colors.grey.shade400),
      // header cells may be two lines tall: keep every cell vertically centred
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FixedColumnWidth(64), // S.No
        1: FlexColumnWidth(2), // name
        2: FlexColumnWidth(1.2), // total amount
        3: FlexColumnWidth(1), // interest
      },
      children: [
        _tr(const [S.no, S.name, S.total, S.interest],
            bold: true,
            header: true,
            bg: Colors.green.shade900,
            fg: Colors.white),
        for (final d in rows)
          _tr([
            '${d.id}',
            d.name,
            money.format(d.principal),
            money.format(d.interest),
          ]),
        _tr(['', S.total, money.format(sumP), money.format(sumI)],
            bold: true, bg: Colors.green.shade900, fg: Colors.white),
      ],
    );
  }

  TableRow _tr(List<String> c,
      {bool bold = false, bool header = false, Color? bg, Color? fg}) {
    final style =
        TextStyle(fontWeight: bold ? FontWeight.bold : null, color: fg);

    // S.No column: header and data are always centred
    Widget noCell(String t) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Text(t, textAlign: TextAlign.center, style: style),
        );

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
        noCell(c[0]),
        nameCell(c[1]),
        amountCell(c[2]),
        amountCell(c[3]),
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