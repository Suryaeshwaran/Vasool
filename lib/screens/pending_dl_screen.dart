import 'package:flutter/material.dart';
import '../data/repo.dart';
import '../models/debtor.dart';
import '../strings.dart';
import 'details_screen.dart';
import 'home_screen.dart' show money;
import 'list_screen.dart';

/// Daily-DL entries that are still pending (balance > 0) and whose
/// start date is more than [_minDays] days before today.
class PendingDlScreen extends StatefulWidget {
  const PendingDlScreen({super.key});

  @override
  State<PendingDlScreen> createState() => _PendingDlScreenState();
}

class _PendingDlScreenState extends State<PendingDlScreen> {
  static const _minDays = 117;

  late final Stream<List<Debtor>> _stream = Repo.i.debtors();

  /// Days elapsed since the start date (date-only, ignores time of day).
  int _age(Debtor d) {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final s = DateTime(d.start.year, d.start.month, d.start.day);
    return today.difference(s).inDays;
  }

  /// Phone: details screen only. Tablet: list screen + details pane.
  void _open(Debtor d) {
    final wide = MediaQuery.of(context).size.width >= 720;
    if (wide) {
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ListScreen(initialSelected: d.id)));
      return;
    }
    final nameStream = Repo.i.debtor(d.id);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          // title follows name edits live
          appBar: AppBar(
            title: StreamBuilder<Debtor?>(
              stream: nameStream,
              builder: (_, s) => Text('${d.id} - ${s.data?.name ?? d.name}'),
            ),
          ),
          body: DetailsView(
            debtorId: d.id,
            onDeleted: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Outstanding Amounts')),
      body: StreamBuilder<List<Debtor>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data!
              .where((d) => d.balance > 0 && _age(d) > _minDays)
              .toList()
            ..sort((a, b) => a.id.compareTo(b.id));

          if (items.isEmpty) {
            return const Center(child: Text('No pending entries'));
          }
          final due = items.fold(0.0, (a, d) => a + d.balance);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(children: [
                // ---- summary strip (same as List screen) ----
                Container(
                  width: double.infinity,
                  color: Colors.green.shade50,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Text(
                    '${S.person} : ${items.length}   ·  ${S.due} ${money.format(due)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(8),
                    children: [
                      // ---- note above the table ----
                      const Padding(
                        padding: EdgeInsets.fromLTRB(8, 4, 8, 10),
                        child: Text(
                          S.notes,
                          textAlign: TextAlign.center,
                          maxLines: 4,
                          softWrap: true,
                          overflow: TextOverflow.visible,
                          style: TextStyle(
                            color: Colors.black,
                            fontStyle: FontStyle.italic,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      Table(
                        border: TableBorder.all(color: Colors.grey.shade400),
                        defaultVerticalAlignment:
                            TableCellVerticalAlignment.middle,
                        columnWidths: const {
                          0: FixedColumnWidth(64), // எண்
                          1: FlexColumnWidth(1.6), // பெயர்
                          2: FlexColumnWidth(1), // பாக்கி
                        },
                        children: [
                          _row(const [S.no, S.name, S.due], header: true),
                          for (final d in items)
                            _row(
                              ['${d.id}', d.name, money.format(d.balance)],
                              onTap: () => _open(d),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

  /// Headers centred; எண் data centred; பெயர் left; பாக்கி right (red, bold).
  TableRow _row(List<String> c,
      {bool header = false, VoidCallback? onTap}) {
    Widget cell(String t,
        {bool right = false, bool center = false, bool red = false}) {
      final w = Padding(
        padding: EdgeInsets.symmetric(horizontal: header ? 6 : 10, vertical: 12),
        child: Text(
          t,
          maxLines: header ? 2 : 1,
          softWrap: header,
          overflow: header ? TextOverflow.visible : TextOverflow.ellipsis,
          textAlign: (header || center)
              ? TextAlign.center
              : (right ? TextAlign.right : TextAlign.left),
          style: TextStyle(
            fontWeight: (header || red) ? FontWeight.bold : null,
            color: red ? Colors.red.shade700 : null,
          ),
        ),
      );
      return onTap == null ? w : InkWell(onTap: onTap, child: w);
    }

    return TableRow(
      decoration: BoxDecoration(color: header ? Colors.green.shade100 : null),
      children: [
        cell(c[0], center: true),
        cell(c[1]),
        cell(c[2], right: true, red: !header),
      ],
    );
  }
}