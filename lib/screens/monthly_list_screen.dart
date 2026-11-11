import 'package:flutter/material.dart';
import '../data/monthly_repo.dart';
import '../models/monthly_loan.dart';
import '../strings.dart';
import 'add_monthly_screen.dart';
import 'home_screen.dart' show money;
import 'monthly_details_screen.dart';

class MonthlyListScreen extends StatefulWidget {
  const MonthlyListScreen({super.key});

  @override
  State<MonthlyListScreen> createState() => _MonthlyListScreenState();
}

class _MonthlyListScreenState extends State<MonthlyListScreen> {
  late final Stream<List<MonthlyLoan>> _stream = MonthlyRepo.i.loans();
  int? _selected; // used on tablets (master-detail)
  String _q = '';

  void _open(MonthlyLoan l, bool wide) {
    if (wide) {
      setState(() => _selected = l.id);
      return;
    }
    final nameStream = MonthlyRepo.i.loan(l.id);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          // title follows name edits live
          appBar: AppBar(
            title: StreamBuilder<MonthlyLoan?>(
              stream: nameStream,
              builder: (_, s) => Text(s.data?.name ?? l.name),
            ),
          ),
          body: MonthlyDetailsView(
            loanId: l.id,
            onDeleted: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('List (Monthly)')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add New (Monthly)',
        onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AddMonthlyScreen())),
        child: const Icon(Icons.add),
      ),
      body: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 720;
        final listPane = _listPane(wide);
        if (!wide) return listPane;
        return Row(children: [
          SizedBox(width: 400, child: listPane),
          const VerticalDivider(width: 1),
          Expanded(
            child: _selected == null
                ? const Center(child: Text('Select a person'))
                : MonthlyDetailsView(
                    key: ValueKey(_selected),
                    loanId: _selected!,
                    onDeleted: () => setState(() => _selected = null),
                  ),
          ),
        ]);
      }),
    );
  }

  Widget _listPane(bool wide) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: TextField(
          onChanged: (v) => setState(() => _q = v),
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search name',
              border: OutlineInputBorder(),
              isDense: true),
        ),
      ),
      Expanded(
        child: StreamBuilder<List<MonthlyLoan>>(
          stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final q = _q.toLowerCase();
            final items = snap.data!
                .where((l) => q.isEmpty || l.name.toLowerCase().contains(q))
                .toList();
            if (items.isEmpty) {
              return const Center(child: Text('No entries'));
            }
            return ListView(
              // extra bottom space so the FAB never covers the last row
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 88),
              children: [
                // Excel-like table: பெயர், மொத்த, பாக்கி
                Table(
                  border: TableBorder.all(color: Colors.grey.shade400),
                  columnWidths: const {
                    0: FixedColumnWidth(50), // N
                    1: FlexColumnWidth(1.6),
                    2: FlexColumnWidth(1),
                    3: FlexColumnWidth(1),
                  },
                  children: [
                    _row(const [S.no, S.name, S.total, S.due], header: true),
                    for (var i = 0; i < items.length; i++)
                      _row(
                        [
                          '${i + 1}', // N: row number
                          items[i].name,
                          money.format(items[i].principal),
                          money.format(items[i].balance),
                        ],
                        selected: wide && items[i].id == _selected,
                        onTap: () => _open(items[i], wide),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ]);
  }

  TableRow _row(List<String> c,
      {bool header = false, bool selected = false, VoidCallback? onTap}) {
    Widget cell(String t, {bool right = false, bool red = false}) {
      final w = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Text(
          t,
          overflow: TextOverflow.ellipsis,
          textAlign: right ? TextAlign.right : TextAlign.left,
          style: TextStyle(
            fontWeight: (header || red) ? FontWeight.bold : null,
            color: red ? Colors.red.shade700 : null,
          ),
        ),
      );
      return onTap == null ? w : InkWell(onTap: onTap, child: w);
    }

    return TableRow(
      decoration: BoxDecoration(
        color: header
            ? Colors.green.shade100
            : (selected ? Colors.green.shade50 : null),
      ),
      children: [
        cell(c[0]),
        cell(c[1]),
        cell(c[2], right: true),
        cell(c[3], right: true, red: !header),
      ],
    );
  }
}