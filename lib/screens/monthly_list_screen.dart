import 'package:material_ui/material_ui.dart';
import '../calc.dart';
import '../data/monthly_repo.dart';
import '../models/monthly_loan.dart';
import '../strings.dart';
import 'add_monthly_screen.dart';
import 'home_screen.dart' show money;
import 'monthly_details_screen.dart';

enum _Filter { active, closed, all }

class MonthlyListScreen extends StatefulWidget {
  const MonthlyListScreen({super.key});

  @override
  State<MonthlyListScreen> createState() => _MonthlyListScreenState();
}

class _MonthlyListScreenState extends State<MonthlyListScreen> {
  late final Stream<List<MonthlyLoan>> _stream = MonthlyRepo.i.loans();
  int? _selected; // used on tablets (master-detail)
  String _q = '';
  _Filter _filter = _Filter.active; // closed entries hidden by default

  // width of the left list panel on tablets
  static const double _leftPaneWidth = 480;

  @override
  void initState() {
    super.initState();
    // One-time migration: writes balance into old entries that lack it.
    // Remove this line after it has run once on your device.
    MonthlyRepo.i.backfillBalance().catchError((_) {});
  }

  String _filterLabel(_Filter f) => switch (f) {
        _Filter.active => 'Active',
        _Filter.closed => 'Closed',
        _Filter.all => 'All',
      };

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
          SizedBox(width: _leftPaneWidth, child: listPane),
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
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        child: TextField(
          onChanged: (v) => setState(() => _q = v),
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search Name / ID / surety',
              border: OutlineInputBorder(),
              isDense: true),
        ),
      ),
      // ---- filter chips ----
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final f in _Filter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(_filterLabel(f)),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 4),
      Expanded(
        child: StreamBuilder<List<MonthlyLoan>>(
          stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final q = _q.toLowerCase();
            final items = snap.data!.where((l) {
              // closed = balance is 0
              final okFilter = switch (_filter) {
                _Filter.active => l.balance > 0,
                _Filter.closed => l.balance <= 0,
                _Filter.all => true,
              };
              // search covers name, ID and surety (ஜாமீன்)
              final okQuery = q.isEmpty ||
                  l.name.toLowerCase().contains(q) ||
                  '${l.id}'.contains(q) ||
                  l.surety.toLowerCase().contains(q);
              return okFilter && okQuery;
            }).toList();
            if (items.isEmpty) {
              return const Center(child: Text('No entries'));
            }
            // people who missed a due date, keyed by loan id
            final overdue = {
              for (final o in Calc.monthlyOverdueList(snap.data!))
                o.loan.id: o
            };
            return ListView(
              // extra bottom space so the FAB never covers the last row
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 88),
              children: [
                // Excel-like table: S.No, பெயர், மொத்த
                Table(
                  border: TableBorder.all(color: Colors.grey.shade400),
                  // header may wrap to two lines: keep cells vertically centred
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  columnWidths: const {
                    0: FixedColumnWidth(68), // loan no. (fits 5 digits)
                    1: FlexColumnWidth(1), // name takes the remaining space
                    // fits a 7-digit amount (e.g. ₹12,34,567) on a phone
                    2: FixedColumnWidth(130),
                  },
                  children: [
                    _row(const [S.no, S.name, S.total], header: true),
                    for (final l in items)
                      _row(
                        [
                          '${l.id}', // loan number (ID), not the row number
                          l.name,
                          money.format(l.principal),
                        ],
                        selected: wide && l.id == _selected,
                        // closed entries (balance 0) are shown in grey
                        closed: l.balance <= 0,
                        overdueMonths: l.balance <= 0
                            ? null
                            : overdue[l.id]?.monthsMissed,
                        onTap: () => _open(l, wide),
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

  /// Header cells are centred (white text on dark green) and may wrap onto
  /// a second line at word boundaries (e.g. "மொத்த" / "தொகை") - never split
  /// inside a word.
  /// Loan-number data cells are centred; other data cells stay as before.
  /// [closed] -> grey row (like fully paid rows in the DL list).
  /// [overdueMonths] != null -> red "missed due" badge in the name cell
  /// and a light red row background.
  TableRow _row(List<String> c,
      {bool header = false,
      bool selected = false,
      bool closed = false,
      int? overdueMonths,
      VoidCallback? onTap}) {
    Widget cell(String t,
        {bool right = false,
        bool red = false,
        bool center = false,
        bool small = false,
        bool badge = false}) {
      final text = Text(
        t,
        maxLines: header ? 2 : 1,
        softWrap: header,
        overflow: header ? TextOverflow.visible : TextOverflow.ellipsis,
        textAlign: (header || center)
            ? TextAlign.center
            : (right ? TextAlign.right : TextAlign.left),
        style: TextStyle(
          // smaller headers fit phones better; S.total one size smaller
          fontSize: header ? (small ? 13 : 14) : null,
          fontWeight: (header || red) ? FontWeight.bold : null,
          color: header
              ? Colors.white
              : red
                  ? Colors.red.shade700
                  : (closed ? Colors.grey.shade600 : null),
        ),
      );
      final w = Padding(
        padding: EdgeInsets.symmetric(horizontal: header ? 6 : 8, vertical: 12),
        child: (badge && overdueMonths != null)
            ? Row(
                children: [
                  Flexible(child: text),
                  const SizedBox(width: 6),
                  _OverdueBadge(overdueMonths),
                ],
              )
            : text,
      );
      return onTap == null ? w : InkWell(onTap: onTap, child: w);
    }

    return TableRow(
      decoration: BoxDecoration(
        color: header
            ? Colors.green.shade900
            : (selected
                ? Colors.green.shade50
                : (closed
                    ? Colors.grey.shade300
                    : (overdueMonths != null ? Colors.red.shade50 : null))),
      ),
      children: [
        cell(c[0], center: true),
        cell(c[1], badge: true),
        cell(c[2], right: true, small: true),
      ],
    );
  }
}

/// Small red pill: warning icon + number of months missed.
class _OverdueBadge extends StatelessWidget {
  final int months;
  const _OverdueBadge(this.months);

  @override
  Widget build(BuildContext context) => Tooltip(
        message: '${S.overdueBadge}: $months ${S.monthsMissed}',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.red.shade700,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.warning_amber_rounded,
                  size: 12, color: Colors.white),
              const SizedBox(width: 2),
              Text('$months',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );
}