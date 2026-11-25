import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../models/debtor.dart';
import '../strings.dart';
import 'details_screen.dart';
import 'home_screen.dart' show money;
import 'list_screen.dart';

/// Minimum age (in days since start date) for an entry to count as pending.
const kPendingMinDays = 117;

/// Pending = balance > 0 and start date more than [kPendingMinDays] days
/// before today (date-only, ignores time of day).
/// Shared by this screen and the Home dashboard so both always match.
bool isPendingDl(Debtor d) {
  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final s = DateTime(d.start.year, d.start.month, d.start.day);
  return d.balance > 0 && today.difference(s).inDays > kPendingMinDays;
}

/// Daily-DL entries that are still pending (see [isPendingDl]).
class PendingDlScreen extends StatefulWidget {
  const PendingDlScreen({super.key});

  @override
  State<PendingDlScreen> createState() => _PendingDlScreenState();
}

class _PendingDlScreenState extends State<PendingDlScreen> {
  late final Stream<List<Debtor>> _stream = Repo.i.debtors();

  bool _showNotes = false; // notes drop-down: collapsed by default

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
              .where(isPendingDl)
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
                    '${S.person} : ${items.length}   /  ${S.due} ${money.format(due)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(8),
                    children: [
                      // ---- notes drop-down: tap the arrow to show / hide ----
                      InkWell(
                        onTap: () => setState(() => _showNotes = !_showNotes),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Icon(
                            _showNotes
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 28,
                          ),
                        ),
                      ),
                      if (_showNotes)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(8, 0, 8, 10),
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
                          0: FixedColumnWidth(68), // எண்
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
            color: header
                ? Colors.white
                : (red ? Colors.red.shade700 : null),
          ),
        ),
      );
      return onTap == null ? w : InkWell(onTap: onTap, child: w);
    }

    return TableRow(
      decoration: BoxDecoration(color: header ? Colors.green.shade900 : null),
      children: [
        cell(c[0], center: true),
        cell(c[1]),
        cell(c[2], right: true, red: !header),
      ],
    );
  }
}