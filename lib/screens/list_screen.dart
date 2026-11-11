import 'package:flutter/material.dart';
import '../data/repo.dart';
import '../models/debtor.dart';
import '../strings.dart';
import 'add_screen.dart';
import 'details_screen.dart';
import 'home_screen.dart' show money;

class ListScreen extends StatefulWidget {
  const ListScreen({super.key});

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  int? _selected; // used on tablets (master-detail)
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.list)),
      floatingActionButton: FloatingActionButton(
        tooltip: S.addNew,
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const AddScreen())),
        child: const Icon(Icons.add),
      ),
      body: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 720;
        final listPane = _ListPane(
          query: _q,
          selected: wide ? _selected : null,
          onQuery: (v) => setState(() => _q = v),
          onTap: (d) {
            if (wide) {
              setState(() => _selected = d.id);
            } else {
              final nameStream = Repo.i.debtor(d.id);
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => Scaffold(
                            // title follows name edits live
                            appBar: AppBar(
                              title: StreamBuilder<Debtor?>(
                                stream: nameStream,
                                builder: (_, s) => Text(
                                    '${d.id} - ${s.data?.name ?? d.name}'),
                              ),
                            ),
                            body: DetailsView(
                              debtorId: d.id,
                              onDeleted: () => Navigator.pop(context),
                            ),
                          )));
            }
          },
        );
        if (!wide) return listPane;
        return Row(children: [
          SizedBox(width: 380, child: listPane),
          const VerticalDivider(width: 1),
          Expanded(
            child: _selected == null
                ? const Center(child: Text('Select a person'))
                : DetailsView(
                    key: ValueKey(_selected),
                    debtorId: _selected!,
                    onDeleted: () => setState(() => _selected = null),
                  ),
          ),
        ]);
      }),
    );
  }
}

class _ListPane extends StatelessWidget {
  final String query;
  final int? selected;
  final ValueChanged<String> onQuery;
  final ValueChanged<Debtor> onTap;
  const _ListPane(
      {required this.query,
      required this.selected,
      required this.onQuery,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: TextField(
          onChanged: onQuery,
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search name / ID',
              border: OutlineInputBorder(),
              isDense: true),
        ),
      ),
      Expanded(
        child: StreamBuilder<List<Debtor>>(
          stream: Repo.i.debtors(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final q = query.toLowerCase();
            final items = snap.data!
                .where((d) =>
                    q.isEmpty ||
                    d.name.toLowerCase().contains(q) ||
                    '${d.id}'.contains(q))
                .toList();
            return ListView(
              // extra bottom space so the FAB never covers the last row
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 88),
              children: [
                Table(
                  border: TableBorder.all(color: Colors.grey.shade400),
                  columnWidths: const {
                    0: FixedColumnWidth(50), // எண்
                    1: FlexColumnWidth(1.6), // name
                    2: FlexColumnWidth(1), // total
                    3: FlexColumnWidth(1), // due
                  },
                  children: [
                    _row(const [S.no, S.name, S.total, S.due], header: true),
                    for (final d in items)
                      _row(
                        [
                          '${d.id}',
                          d.name,
                          money.format(d.principal),
                          money.format(d.balance),
                        ],
                        // பாக்கி is 0 -> fully paid: grey, like a disabled row
                        paid: d.balance <= 0,
                        selected: d.id == selected,
                        onTap: () => onTap(d),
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
      {bool header = false,
      bool paid = false,
      bool selected = false,
      VoidCallback? onTap}) {
    final grey = Colors.grey.shade600;

    Widget cell(String t, {bool right = false, bool due = false}) {
      final w = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Text(
          t,
          overflow: TextOverflow.ellipsis,
          textAlign: right ? TextAlign.right : TextAlign.left,
          style: TextStyle(
            fontWeight: (header || due) ? FontWeight.bold : null,
            color: paid ? grey : (due ? Colors.red.shade700 : null),
          ),
        ),
      );
      return onTap == null ? w : InkWell(onTap: onTap, child: w);
    }

    return TableRow(
      decoration: BoxDecoration(
        color: header
            ? Colors.green.shade100
            : selected
                ? Colors.green.shade50
                : paid
                    ? Colors.grey.shade300
                    : null,
      ),
      children: [
        cell(c[0]),
        cell(c[1]),
        cell(c[2], right: true),
        cell(c[3], right: true, due: !header),
      ],
    );
  }
}