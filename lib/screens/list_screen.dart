import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../calc.dart';
import '../data/repo.dart';
import '../models/debtor.dart';
import '../strings.dart';
import 'add_screen.dart';
import 'details_screen.dart';
import 'home_screen.dart' show money;

class ListScreen extends StatefulWidget {
  /// Person to show in the right pane on tablets (e.g. from Pending DL).
  final int? initialSelected;
  const ListScreen({super.key, this.initialSelected});

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  late int? _selected = widget.initialSelected; // used on tablets (master-detail)
  String _q = '';

  // width of the left list panel on tablets
  static const double _leftPaneWidth = 480;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('List')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add New',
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
          SizedBox(width: _leftPaneWidth, child: listPane),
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

enum _Filter { pending, paid, all }

enum _Sort { id, name, balance }

class _ListPane extends StatefulWidget {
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
  State<_ListPane> createState() => _ListPaneState();
}

class _ListPaneState extends State<_ListPane> {
  // created once, so filter / sort changes don't re-subscribe to Firestore
  late final Stream<List<Debtor>> _stream = Repo.i.debtors();
  final _sc = ScrollController();
  final _showTop = ValueNotifier<bool>(false);

  _Filter _filter = _Filter.pending; // hide fully paid people by default
  _Sort _sort = _Sort.id;

  // payments received THIS week (Mon-Sun) per debtor id, for the "!" alert
  StreamSubscription<Map<int, double>>? _paidSub;
  String _paidKey = '';
  Map<int, double>? _paid;

  static const _hPad = 8.0;
  static const _noColWidth = 68.0; // S.No column (wide enough for its title)
  static const _pageSize = 50; // records shown per page
  int _page = 0; // 0 = 1-50, 1 = 51-100, ...

  @override
  void initState() {
    super.initState();
    _sc.addListener(() {
      final show = _sc.hasClients && _sc.offset > 600;
      if (show != _showTop.value) _showTop.value = show;
    });
  }

  @override
  void didUpdateWidget(covariant _ListPane old) {
    super.didUpdateWidget(old);
    // a new search text starts again from the first page
    if (old.query != widget.query) _page = 0;
  }

  /// Back to the first page (used when filter / sort change).
  void _resetPage() {
    _page = 0;
    if (_sc.hasClients) _sc.jumpTo(0);
  }

  @override
  void dispose() {
    _paidSub?.cancel();
    _sc.dispose();
    _showTop.dispose();
    super.dispose();
  }

  /// (Re)subscribes to this week's payments only when the set of customers
  /// to watch or the week itself changes - not on search / filter / sort.
  void _watchPaid(List<int> ids) {
    final from = Calc.weekStart(), to = Calc.weekEnd();
    final key = '${ids.join(",")}|${Repo.dayKey(from)}';
    if (key == _paidKey) return;
    _paidKey = key;
    _paidSub?.cancel();
    _paidSub = Repo.i.paidPerDebtor(ids, from, to).listen((m) {
      if (mounted) setState(() => _paid = m);
    }, onError: (_) {});
  }

  String _filterLabel(_Filter f) => switch (f) {
        _Filter.pending => 'Pending',
        _Filter.paid => 'Paid',
        _Filter.all => 'All',
      };

  String _sortLabel(_Sort s) => switch (s) {
        _Sort.id => 'By ID',
        _Sort.name => 'By name',
        _Sort.balance => 'Highest due first',
      };

  List<Debtor> _apply(List<Debtor> all) {
    final q = widget.query.toLowerCase();
    final items = all.where((d) {
      final okFilter = switch (_filter) {
        _Filter.pending => d.balance > 0,
        _Filter.paid => d.balance <= 0,
        _Filter.all => true,
      };
      // search covers name, ID and surety (ஜாமீன்)
      final okQuery = q.isEmpty ||
          d.name.toLowerCase().contains(q) ||
          '${d.id}'.contains(q) ||
          d.surety.toLowerCase().contains(q);
      return okFilter && okQuery;
    }).toList();
    switch (_sort) {
      case _Sort.id:
        items.sort((a, b) => a.id.compareTo(b.id));
      case _Sort.name:
        items.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case _Sort.balance:
        items.sort((a, b) => b.balance.compareTo(a.balance));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      // ---- search ----
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        child: TextField(
          onChanged: widget.onQuery,
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search name / ID / surety',
              border: OutlineInputBorder(),
              isDense: true),
        ),
      ),
      // ---- filter chips + sort menu ----
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final f in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_filterLabel(f)),
                      selected: _filter == f,
                      onSelected: (_) => setState(() {
                        _filter = f;
                        _resetPage();
                      }),
                    ),
                  ),
              ]),
            ),
          ),
          PopupMenuButton<_Sort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (s) => setState(() {
              _sort = s;
              _resetPage();
            }),
            itemBuilder: (_) => [
              for (final s in _Sort.values)
                PopupMenuItem(value: s, child: Text(_sortLabel(s))),
            ],
          ),
        ]),
      ),
      Expanded(
        child: StreamBuilder<List<Debtor>>(
          stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            // customers who can get the weekly "!" alert (whole list, so the
            // subscription does not change with search / filter)
            _watchPaid([
              for (final d in snap.data!)
                if (d.balance > 0 && Calc.inWeeklyWindow(d)) d.id
            ]);
            final filtered = _apply(snap.data!);
            // totals always cover the whole filtered list
            final due = filtered.fold(0.0, (a, d) => a + d.balance);

            // ---- paging: 50 per page, < > pager only when > 50 ----
            final pages = (filtered.length / _pageSize).ceil();
            final page = _page >= pages ? (pages == 0 ? 0 : pages - 1) : _page;
            final start = page * _pageSize;
            final end = (start + _pageSize).clamp(0, filtered.length);
            final items = filtered.sublist(start, end);

            return Column(children: [
              // ---- summary strip + pager (same line, pager on the right) ----
              Container(
                width: double.infinity,
                color: Colors.green.shade50,
                padding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
                constraints: const BoxConstraints(minHeight: 36),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      '${S.person} : ${filtered.length}   /  ${S.due} ${money.format(due)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (filtered.length > _pageSize) ...[
                    IconButton(
                      tooltip: 'Previous',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.chevron_left),
                      onPressed: page > 0
                          ? () => setState(() {
                                _page = page - 1;
                                if (_sc.hasClients) _sc.jumpTo(0);
                              })
                          : null,
                    ),
                    IconButton(
                      tooltip: 'Next',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.chevron_right),
                      onPressed: page < pages - 1
                          ? () => setState(() {
                                _page = page + 1;
                                if (_sc.hasClients) _sc.jumpTo(0);
                              })
                          : null,
                    ),
                  ],
                ]),
              ),
              // ---- sticky header (outside the scrolling list) ----
              Padding(
                padding: const EdgeInsets.fromLTRB(_hPad, 6, _hPad, 0),
                child: _tableRow(const [S.no, S.name, S.total, S.due],
                    header: true),
              ),
              // ---- lazy list: only visible rows are built ----
              Expanded(
                child: Stack(children: [
                  items.isEmpty
                      ? const Center(child: Text('No entries'))
                      : Scrollbar(
                          controller: _sc,
                          thumbVisibility: true,
                          interactive: true,
                          child: ListView.builder(
                            controller: _sc,
                            // extra bottom space so the FAB never covers the last row
                            padding:
                                const EdgeInsets.fromLTRB(_hPad, 0, _hPad, 88),
                            itemCount: items.length,
                            itemBuilder: (_, i) {
                              final d = items[i];
                              return _tableRow(
                                [
                                  '${d.id}',
                                  d.name,
                                  money.format(d.principal),
                                  money.format(d.balance),
                                ],
                                // பாக்கி is 0 -> fully paid: grey, like a disabled row
                                paid: d.balance <= 0,
                                // start date > 117 days: light red row
                                outstanding: Calc.isOutstanding(d),
                                // nothing paid this week (Mon-Sun): "!" badge
                                alert: _paid != null &&
                                    _paid!.containsKey(d.id) &&
                                    Calc.weeklyAlert(d, _paid![d.id]!),
                                selected: d.id == widget.selected,
                                onTap: () => widget.onTap(d),
                              );
                            },
                          ),
                        ),
                  // ---- back to top ----
                  Positioned(
                    left: 12,
                    bottom: 16,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _showTop,
                      builder: (_, show, _) => show
                          ? FloatingActionButton.small(
                              heroTag: 'list_top',
                              tooltip: 'Back to top',
                              onPressed: () => _sc.animateTo(0,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeOut),
                              child: const Icon(Icons.keyboard_arrow_up),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ]),
              ),
            ]);
          },
        ),
      ),
    ]);
  }

  /// One bordered row (header or data), same look as the Monthly list table.
  /// Header cells are centred and may wrap onto a second line at word
  /// boundaries (e.g. "மொத்த" / "தொகை") - words are never split mid-letter.
  Widget _tableRow(List<String> c,
      {bool header = false,
      bool paid = false,
      bool outstanding = false,
      bool alert = false,
      bool selected = false,
      VoidCallback? onTap}) {
    final line = BorderSide(color: Colors.grey.shade400);
    final grey = Colors.grey.shade600;

    Widget cell(String t,
        {bool right = false,
        bool due = false,
        bool last = false,
        bool center = false,
        bool small = false,
        bool badge = false}) {
      final text = Text(
          t,
          // header: wrap at spaces (max 2 lines); data rows stay single line
          maxLines: header ? 2 : 1,
          softWrap: header,
          overflow: header ? TextOverflow.visible : TextOverflow.ellipsis,
          textAlign: (header || center)
              ? TextAlign.center
              : (right ? TextAlign.right : TextAlign.left),
          style: TextStyle(
            // smaller headers fit phones better; S.total one size smaller
            fontSize: header ? (small ? 13 : 14) : null,
            fontWeight: (header || due) ? FontWeight.bold : null,
            color: header
                ? Colors.white
                : paid
                    ? grey
                    : (due ? Colors.red.shade700 : null),
          ),
        );
      return Container(
        alignment: (header || center) ? Alignment.center : null,
        padding: EdgeInsets.symmetric(
            horizontal: header ? 6 : 10, vertical: 12),
        decoration:
            BoxDecoration(border: last ? null : Border(right: line)),
        child: (badge && alert)
            ? Row(children: [
                const _AlertBadge(), // "!" before the name
                const SizedBox(width: 6),
                Flexible(child: text),
              ])
            : text,
      );
    }

    final cells = Row(
      // header: stretch so column borders span the full (possibly 2-line) height
      crossAxisAlignment:
          header ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
      children: [
        SizedBox(width: _noColWidth, child: cell(c[0], center: true)),
        Expanded(flex: 14, child: cell(c[1], badge: true)),
        Expanded(flex: 12, child: cell(c[2], right: true, small: true)),
        Expanded(
            flex: 10, child: cell(c[3], right: true, due: !header, last: true)),
      ],
    );

    final row = Container(
      decoration: BoxDecoration(
        color: header
            ? Colors.green.shade900
            : selected
                ? Colors.green.shade50
                : paid
                    ? Colors.grey.shade300
                    : outstanding
                        ? Colors.red.shade100 // start date > 117 days
                        : null,
        border: Border(
          left: line,
          right: line,
          bottom: line,
          top: header ? line : BorderSide.none,
        ),
      ),
      child: header ? IntrinsicHeight(child: cells) : cells,
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// Small red pill with the "!" warning icon (same icon as the Monthly list).
class _AlertBadge extends StatelessWidget {
  const _AlertBadge();

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Weekly payment not received this week',
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Colors.red.shade700,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.warning_amber_rounded,
              size: 16, color: Colors.white),
        ),
      );
}