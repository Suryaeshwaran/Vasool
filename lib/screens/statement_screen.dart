import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../data/monthly_repo.dart';
import '../data/repo.dart';
import '../strings.dart';
import 'home_screen.dart' show money;
import 'pending_dl_screen.dart' show isPendingDl;

/// Statement: Daily-DL + Monthly totals for a chosen month,
/// and a Yearly summary (same items as Show Profits on Home) for a chosen year.
/// The Yearly section is collapsed by default; tap its title to show / hide.
class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key});

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  // ---------------- Monthly ----------------
  late DateTime _month;
  bool _loading = true;
  String? _error;
  int _req = 0; // ignores results of an older month if the user switched fast

  // totals for the selected month
  double _dP = 0, _dI = 0, _mP = 0, _mI = 0;

  // ---------------- Yearly ----------------
  late int _year;
  bool _yLoading = true;
  String? _yError;
  int _yReq = 0;
  bool _showYearly = false; // collapsed by default

  // yearly items
  double _dlLending = 0, _mlLending = 0;
  double _circulating = 0, _pending = 0, _profit = 0;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month); // current month by default
    _year = n.year; // current year by default
    _load();
    _loadYear();
  }

  // ================= Monthly =================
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

  // ================= Yearly =================
  void _setYear(int y) {
    setState(() => _year = y);
    _loadYear();
  }

  Future<void> _pickYear() async {
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: const EdgeInsets.all(8),
        content: SizedBox(
          width: 300,
          height: 300,
          child: YearPicker(
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
            selectedDate: DateTime(_year),
            onChanged: (d) => Navigator.pop(ctx, d),
          ),
        ),
      ),
    );
    if (picked != null) _setYear(picked.year);
  }

  Future<void> _loadYear() async {
    final req = ++_yReq;
    setState(() {
      _yLoading = true;
      _yError = null;
    });
    try {

      // Debtors / loans whose starting date is in the selected year
      final daily = (await Repo.i.debtors().first)
          .where((d) => d.start.year == _year)
          .toList();
      final monthly = (await MonthlyRepo.i.loans().first)
          .where((l) => l.start.year == _year)
          .toList();

      // DL Lending = sum of Daily-DL principal (start date in the year)
      final dlLending = daily.fold(0.0, (a, d) => a + d.principal);
      // ML Lending = sum of Monthly principal (start date in the year)
      final mlLending = monthly.fold(0.0, (a, l) => a + l.principal);

      // சுழற்சி தொகை = Daily outstanding balance + Monthly balance
      final circulating = daily.fold(0.0, (a, d) => a + d.balance) +
          monthly.fold(0.0, (a, l) => a + l.balance);

      // நிலுவைத் தொகை = Daily pending balances (same rule as Outstanding Amounts)
      final pending =
          daily.where(isPendingDl).fold(0.0, (a, d) => a + d.balance);

      // லாபம் = Daily interest + Monthly collected amount
      final profit = daily.fold(0.0, (a, d) => a + d.interest) +
          monthly.fold(0.0, (a, l) => a + l.collected);

      if (!mounted || req != _yReq) return;
      setState(() {
        _dlLending = dlLending;
        _mlLending = mlLending;
        _circulating = circulating;
        _pending = pending;
        _profit = profit;
        _yLoading = false;
      });
    } catch (e) {
      if (!mounted || req != _yReq) return;
      setState(() {
        _yError = '$e';
        _yLoading = false;
      });
    }
  }

  // ================= UI =================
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
              // ---------------- Monthly ----------------
              _title('Monthly'),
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
              // ---------------- Yearly (show / hide) ----------------
              const SizedBox(height: 28),
              // same look as the Profits button on the Home screen
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () =>
                      setState(() => _showYearly = !_showYearly),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // down arrow = hidden, up arrow = shown
                      Icon(
                          _showYearly
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          color: Colors.white),
                      const SizedBox(width: 6),
                      const Text('Yearly',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(width: 6),
                      Icon(
                          _showYearly
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          color: Colors.white),
                    ],
                  ),
                ),
              ),
              if (_showYearly) ...[
                const SizedBox(height: 12),
                _yearBar(),
                if (_yError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_yError!,
                        style: const TextStyle(color: Colors.red)),
                  ),
                const SizedBox(height: 16),
                if (_yLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_yError == null)
                  _yearItems(),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  /// Section title with a divider line on both sides (same as Home screen).
  /// When [onTap] is given the title is a show / hide toggle with a
  /// down arrow (hidden) or up arrow (shown) before and after the text.
  Widget _title(String text, {bool expanded = false, VoidCallback? onTap}) {
    final arrow = Icon(
      expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
      size: 22,
      color: Colors.black,
    );
    final label = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onTap != null) ...[arrow, const SizedBox(width: 4)],
          Text(
            text,
            style: const TextStyle(
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: Colors.black,
            ),
          ),
          if (onTap != null) ...[const SizedBox(width: 4), arrow],
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const Expanded(child: Divider(thickness: 1)),
          onTap == null ? label : InkWell(onTap: onTap, child: label),
          const Expanded(child: Divider(thickness: 1)),
        ],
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

  // ---- year picker bar (centre) ----
  Widget _yearBar() => Card(
        child: Row(
          children: [
            IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Previous year',
                onPressed: () => _setYear(_year - 1)),
            Expanded(
              child: InkWell(
                onTap: _pickYear,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.calendar_month,
                          size: 20, color: Colors.green.shade700),
                      const SizedBox(width: 8),
                      Text('$_year',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Next year',
                onPressed: () => _setYear(_year + 1)),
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

  /// Two thin parallel lines (used before and after the Total row).
  Widget _doubleLine() => Column(
        children: [
          Divider(height: 1, thickness: 1, color: Colors.green.shade900),
          const SizedBox(height: 3),
          Divider(height: 1, thickness: 1, color: Colors.green.shade900),
        ],
      );

  // ---- Yearly items: same style as Show Profits on the Home screen ----
  Widget _yearItems() {
    final items = <(String, String)>[
      (S.dlLendamount, money.format(_dlLending)),
      (S.mlLendamount, money.format(_mlLending)),
      (S.total, money.format(_dlLending + _mlLending)),
      (S.circulatingAmount, money.format(_circulating)),
      (S.pendingAmount, money.format(_pending)),
      (S.profit, money.format(_profit)),
    ];
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.green.shade900, width: 1.2),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            _YearItem(items[i].$1, items[i].$2),
            if (i < items.length - 1)
              // two lines before and after the Total row (index 2)
              (i == 1 || i == 2)
                  ? _doubleLine()
                  : Divider(
                      height: 1, thickness: 1, color: Colors.green.shade100),
          ],
        ],
      ),
    );
  }
}

/// One line: label on the left, amount on the right (print only).
class _YearItem extends StatelessWidget {
  final String label, value;
  const _YearItem(this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.green.shade800)),
            ),
            Text(value,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold)),
            // same right gutter as the Home dashboard, so amounts line up alike
            const SizedBox(width: 30),
          ],
        ),
      );
}