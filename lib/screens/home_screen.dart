import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../calc.dart';
import '../data/monthly_repo.dart';
import '../data/repo.dart';
import '../models/debtor.dart';
import '../models/monthly_loan.dart';
import '../strings.dart';
import 'add_monthly_screen.dart';
import 'add_screen.dart';
import 'details_screen.dart';
import 'list_screen.dart';
import 'monthly_list_screen.dart';
import 'monthly_reports_screen.dart';
import 'pending_dl_screen.dart';
import 'reports_screen.dart';
import 'reset_counter_screen.dart';
import 'statement_screen.dart';

final money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

/// SharedPreferences key: the day (yyyy-MM-dd) the overdue popup was last shown.
const _kOverdueShownOn = 'overdue_popup_shown_on';

Future<void> _confirmLogout(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Sign-out?'),
      content: const Text('You will need to sign in with Google again.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign-out')),
      ],
    ),
  );
  if (ok == true) await Repo.i.signOut();
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Dashboard is hidden by default.
  bool _showStats = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkOverdue());
  }

/// Every app open: list the Monthly people who missed their due date.
Future<void> _checkOverdue() async {
  try {
    final loans = await MonthlyRepo.i.loans().first;
    final list = Calc.monthlyOverdueList(loans);
    if (list.isEmpty || !mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => _OverdueDialog(list),
    );
  } catch (_) {
    // never block the home screen because of this check
  }
}

  void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  ButtonStyle get _bigButtonStyle => FilledButton.styleFrom(
        backgroundColor: Colors.green.shade900,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(S.appName,
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Reset counter',
            onPressed: () => _open(context, const ResetCounterScreen()),
          ),
          TextButton(
            onPressed: () => _confirmLogout(context),
            child: const Text('Sign-out',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600)),
          ),
          IconButton(
            icon: const Icon(Icons.exit_to_app),
            tooltip: 'Exit',
            onPressed: () => SystemNavigator.pop(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // ---------------- Company name (tap to edit) ----------------
                    const _CompanyTitle(),
                    const SizedBox(height: 20),
                    // ---------------- Daily ----------------
                    const _SectionDivider('Daily-DL'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _MenuButton(
                            icon: Icons.person_add_alt_1,
                            label: 'Add New',
                            onTap: () => _open(context, const AddScreen()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MenuButton(
                            icon: Icons.list_alt,
                            label: 'List',
                            onTap: () => _open(context, const ListScreen()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MenuButton(
                            icon: Icons.bar_chart,
                            label: 'Reports',
                            onTap: () =>
                                _open(context, const ReportsScreen()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    // ---------------- Monthly ----------------
                    const _SectionDivider('Monthly'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _MenuButton(
                            icon: Icons.person_add_alt_1,
                            label: 'Add New',
                            onTap: () =>
                                _open(context, const AddMonthlyScreen()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MenuButton(
                            icon: Icons.list_alt,
                            label: 'List',
                            onTap: () =>
                                _open(context, const MonthlyListScreen()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MenuButton(
                            icon: Icons.bar_chart,
                            label: 'Reports',
                            onTap: () =>
                                _open(context, const MonthlyReportsScreen()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    // ---------------- Weekly Profit ----------------
                    const _SectionDivider(S.weeklyProfit, fontSize: 14),
                    const SizedBox(height: 12),
                    const _WeeklyProfit(),
                    const SizedBox(height: 28),
                    // ---------------- Pending DL ----------------
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: _bigButtonStyle,
                        onPressed: () =>
                            _open(context, const PendingDlScreen()),
                        child: const Text('Outstanding Amounts',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // ---------------- Statement ----------------
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: _bigButtonStyle,
                        onPressed: () =>
                            _open(context, const StatementScreen()),
                        child: const Text('Statement',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // ---------------- Show / Hide Profits ----------------
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: _bigButtonStyle,
                        onPressed: () =>
                            setState(() => _showStats = !_showStats),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // down arrow = hidden, up arrow = shown
                            Icon(
                                _showStats
                                    ? Icons.keyboard_arrow_up
                                    : Icons.keyboard_arrow_down,
                                color: Colors.white),
                            const SizedBox(width: 6),
                            const Text('Profits',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(width: 6),
                            Icon(
                                _showStats
                                    ? Icons.keyboard_arrow_up
                                    : Icons.keyboard_arrow_down,
                                color: Colors.white),
                          ],
                        ),
                      ),
                    ),
                    if (_showStats) ...[
                      const SizedBox(height: 12),
                      const _Dashboard(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Company name at the top of Home: loaded from the database,
/// tap to edit it in a pop-up (saved at users/{uid}/meta/company).
class _CompanyTitle extends StatefulWidget {
  const _CompanyTitle();

  @override
  State<_CompanyTitle> createState() => _CompanyTitleState();
}

class _CompanyTitleState extends State<_CompanyTitle> {
  late final Stream<String> _stream = Repo.i.company();

  Future<void> _edit(String current) async {
    final ctl = TextEditingController(text: current);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Company name'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (v == null) return;
    try {
      await Repo.i.setCompany(v);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Save failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<String>(
        stream: _stream,
        builder: (context, s) {
          final name = s.data ?? Repo.defaultCompany;
          return InkWell(
            onTap: () => _edit(name),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.black,
                ),
              ),
            ),
          );
        },
      );
}

/// Popup: Monthly people who have missed their interest due date.
class _OverdueDialog extends StatelessWidget {
  final List<MonthlyOverdue> list;
  const _OverdueDialog(this.list);

  @override
  Widget build(BuildContext context) {
    final totalShort = list.fold(0.0, (a, o) => a + o.shortfall);
    final red = Colors.red.shade700;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      title: Row(
        children: [
          Expanded(
            child: Text('${S.overdueTitle} : ${list.length}',
                style: TextStyle(
                    color: red, fontSize: 14, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: list.length,
          separatorBuilder: (_, _) => const Divider(height: 16),
          itemBuilder: (_, i) {
            final o = list[i];
            return Row(
              children: [
                Expanded(
                  child: Text('${o.loan.id} - ${o.loan.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 15)),
                ),
                const SizedBox(width: 8),
                Text(money.format(o.shortfall),
                    style: TextStyle(
                        color: red,
                        fontWeight: FontWeight.bold,
                        fontSize: 15)),
              ],
            );
          },
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      actions: [
        Row(
          children: [
            Expanded(
              child: Text('${S.total}: ${money.format(totalShort)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Colors.green.shade900),
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Weekly Profit: pending (not fully paid) DL customers whose start date is
/// within 117 days.
/// Total = sum of their weekly amounts (6% of total amount),
/// Paid = payments dated Mon-Sun of this week (saved from the details screen),
/// Due = sum of the weekly amounts (6%) of customers who paid nothing this
/// week (paid = 0). Customers who paid anything, even part, are left out.
class _WeeklyProfit extends StatefulWidget {
  const _WeeklyProfit();

  @override
  State<_WeeklyProfit> createState() => _WeeklyProfitState();
}

class _WeeklyProfitState extends State<_WeeklyProfit> {
  late final Stream<List<Debtor>> _daily = Repo.i.debtors();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Debtor>>(
        stream: _daily,
        builder: (context, s) {
          if (s.hasError) return Center(child: Text('${s.error}'));
          if (!s.hasData) {
            return const SizedBox(
              height: 64,
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          final eligible = s.data!.where((d) => Calc.inWeeklyTotal(d)).toList();
          final total =
              eligible.fold(0.0, (a, d) => a + Calc.weeklyAmount(d.principal));
          return Column(children: [
            _WeeklyTable(
              customers: eligible,
              total: total,
              from: Calc.weekStart(),
              to: Calc.weekEnd(),
            ),
            // TEMP DEBUG: remove this line and _DebugWeeklyList below.
            _DebugWeeklyList(eligible),
          ]);
        },
      );
}

/// Opens the customer's details screen (same route as the List screen).
void _openDetails(BuildContext context, Debtor d) {
  final nameStream = Repo.i.debtor(d.id);
  Navigator.push(
      context,
      MaterialPageRoute(
          builder: (ctx) => Scaffold(
                // title follows name edits live
                appBar: AppBar(
                  title: StreamBuilder<Debtor?>(
                    stream: nameStream,
                    builder: (_, s) =>
                        Text('${d.id} - ${s.data?.name ?? d.name}'),
                  ),
                ),
                body: DetailsView(
                  debtorId: d.id,
                  onDeleted: () => Navigator.pop(ctx),
                ),
              )));
}

/// TEMP DEBUG: lists the customers counted in the Weekly Total
/// (ID, Principal, Due 6%, Paid this week) with a sum row. Delete this class
/// and its usage in _WeeklyProfitState.build when no longer needed.
class _DebugWeeklyList extends StatefulWidget {
  final List<Debtor> customers;
  const _DebugWeeklyList(this.customers);

  @override
  State<_DebugWeeklyList> createState() => _DebugWeeklyListState();
}

class _DebugWeeklyListState extends State<_DebugWeeklyList> {
  static final _fmt2 = NumberFormat('#,##0.00', 'en_IN');
  static final _fmt0 = NumberFormat('#,##0', 'en_IN');

  /// Whole amounts without ".00" (600 not 600.00); keeps decimals otherwise.
  static String _fmt(double v) =>
      (v * 100).round() % 100 == 0 ? _fmt0.format(v) : _fmt2.format(v);

  late String _key = _keyOf(widget.customers);
  late Stream<Map<int, double>> _paid = _subscribe();

  static String _keyOf(List<Debtor> c) =>
      '${c.map((d) => d.id).join(",")}|${Repo.dayKey(Calc.weekStart())}';

  Stream<Map<int, double>> _subscribe() => Repo.i.paidPerDebtor(
      [for (final d in widget.customers) d.id],
      Calc.weekStart(),
      Calc.weekEnd());

  @override
  void didUpdateWidget(covariant _DebugWeeklyList old) {
    super.didUpdateWidget(old);
    // re-subscribe only when the customer set or the week changes
    final k = _keyOf(widget.customers);
    if (k != _key) {
      _key = k;
      _paid = _subscribe();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = [...widget.customers]..sort((a, b) => a.id.compareTo(b.id));
    final sumPrincipal = rows.fold(0.0, (a, d) => a + d.principal);
    final sumDue = rows.fold(0.0, (a, d) => a + Calc.weeklyAmount(d.principal));
    final line = BorderSide(color: Colors.grey.shade400);

    Widget cell(String t,
            {bool header = false,
            bool bold = false,
            bool last = false,
            VoidCallback? onTap}) =>
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration:
                  BoxDecoration(border: last ? null : Border(right: line)),
              child: Text(
                t,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: header ? 13 : 12,
                  fontWeight: (header || bold) ? FontWeight.bold : null,
                  color: header
                      ? Colors.white
                      : (onTap != null ? Colors.blue.shade800 : null),
                  decoration: onTap != null ? TextDecoration.underline : null,
                ),
              ),
            ),
          ),
        );

    Widget row(List<String> c,
            {bool header = false,
            bool bold = false,
            Color? bg,
            VoidCallback? onTapId}) =>
        Container(
          decoration: BoxDecoration(
            color: header ? Colors.green.shade900 : bg,
            border: Border(left: line, right: line, bottom: line),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                cell(c[0], header: header, bold: bold, onTap: onTapId),
                cell(c[1], header: header, bold: bold),
                cell(c[2], header: header, bold: bold),
                cell(c[3], header: header, bold: bold, last: true),
              ],
            ),
          ),
        );

    return StreamBuilder<Map<int, double>>(
      stream: _paid,
      builder: (context, snap) {
        final paid = snap.data;
        double paidOf(Debtor d) => paid?[d.id] ?? 0;
        final sumPaid = rows.fold(0.0, (a, d) => a + paidOf(d));
        String paidText(double v) => paid == null ? '...' : _fmt(v);

        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(children: [
            row(const ['ID', 'Principal', 'Due (6%)', 'Paid'], header: true),
            for (final d in rows)
              row([
                '${d.id}',
                _fmt(d.principal),
                _fmt(Calc.weeklyAmount(d.principal)),
                paidText(paidOf(d)),
              ], onTapId: () => _openDetails(context, d)),
            row([
              'Sum (${rows.length})',
              _fmt(sumPrincipal),
              _fmt(sumDue),
              paidText(sumPaid),
            ], bold: true, bg: Colors.grey.shade200),
          ]),
        );
      },
    );
  }
}

class _WeeklyTable extends StatefulWidget {
  final List<Debtor> customers;
  final double total;
  final DateTime from, to;
  const _WeeklyTable(
      {required this.customers,
      required this.total,
      required this.from,
      required this.to});

  List<int> get ids => [for (final d in customers) d.id];

  @override
  State<_WeeklyTable> createState() => _WeeklyTableState();
}

class _WeeklyTableState extends State<_WeeklyTable> {
  late String _key = _keyOf(widget);
  late Stream<Map<int, double>> _paid =
      Repo.i.paidPerDebtor(widget.ids, widget.from, widget.to);

  static String _keyOf(_WeeklyTable w) =>
      '${w.ids.join(",")}|${Repo.dayKey(w.from)}';

  @override
  void didUpdateWidget(covariant _WeeklyTable old) {
    super.didUpdateWidget(old);
    // re-subscribe only when the customer set or the week changes
    final k = _keyOf(widget);
    if (k != _key) {
      _key = k;
      _paid = Repo.i.paidPerDebtor(widget.ids, widget.from, widget.to);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<int, double>>(
        stream: _paid,
        builder: (context, snap) {
          final m = snap.data;
          // Credit = payments this week by the customers in the Total
          final credit = m == null
              ? null
              : widget.customers.fold(0.0, (a, d) => a + (m[d.id] ?? 0));
          // Due = weekly amount (6%) of customers with paid = 0 this week
          final due = m == null
              ? null
              : widget.customers
                  .where((d) => (m[d.id] ?? 0) <= 0.009)
                  .fold(0.0, (a, d) => a + Calc.weeklyAmount(d.principal));
          return Column(children: [
            _row(const [S.total, S.credit, S.due], header: true),
            _row([
              money.format(widget.total),
              credit == null ? '...' : money.format(credit),
              due == null ? '...' : money.format(due),
            ]),
          ]);
        },
      );

  /// Same look as the list_screen table: dark green header, grey borders.
  Widget _row(List<String> c, {bool header = false}) {
    final line = BorderSide(color: Colors.grey.shade400);
    Widget cell(String t, {bool last = false, bool due = false}) => Container(
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(
              horizontal: header ? 6 : 10, vertical: 12),
          decoration: BoxDecoration(border: last ? null : Border(right: line)),
          child: Text(
            t,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: header ? 14 : null,
              fontWeight: (header || due) ? FontWeight.bold : null,
              color: header
                  ? Colors.white
                  : (due ? Colors.red.shade700 : null),
            ),
          ),
        );
    return Container(
      decoration: BoxDecoration(
        color: header ? Colors.green.shade900 : null,
        border: Border(
          left: line,
          right: line,
          bottom: line,
          top: header ? line : BorderSide.none,
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: cell(c[0])),
            Expanded(child: cell(c[1])),
            Expanded(child: cell(c[2], last: true, due: !header)),
          ],
        ),
      ),
    );
  }
}

/// Combined totals of Daily + Monthly, one item per line in a thin green border.
class _Dashboard extends StatefulWidget {
  const _Dashboard();

  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard> {
  late final Stream<List<Debtor>> _daily = Repo.i.debtors();
  late final Stream<List<MonthlyLoan>> _monthly = MonthlyRepo.i.loans();
  late final Stream<double> _capital = Repo.i.capital();

  /// முதலீட்டுத் தொகை is keyed in by the user.
  Future<void> _editCapital(double current) async {
    final ctl = TextEditingController(
        text: current == 0
            ? ''
            : current.toStringAsFixed(current % 1 == 0 ? 0 : 2));
    final v = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.investmentAmount),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
          ],
          decoration: const InputDecoration(
              prefixText: '₹ ', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, double.tryParse(ctl.text) ?? 0),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (v == null) return;
    try {
      await Repo.i.setCapital(v);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Save failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Debtor>>(
      stream: _daily,
      builder: (context, d) => StreamBuilder<List<MonthlyLoan>>(
        stream: _monthly,
        builder: (context, m) => StreamBuilder<double>(
          stream: _capital,
          builder: (context, c) {
            if (!d.hasData || !m.hasData || !c.hasData) {
              return const SizedBox(
                height: 64,
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            }
            final daily = d.data!;
            final monthly = m.data!;
            final capital = c.data!;

            double dSum(double Function(Debtor) f) =>
                daily.fold(0.0, (a, x) => a + f(x));
            double mSum(double Function(MonthlyLoan) f) =>
                monthly.fold(0.0, (a, x) => a + f(x));

            // சுழற்சி தொகை = Daily outstanding balance + Monthly balance
            final total =
                dSum((x) => x.balance) +
                mSum((x) => x.balance);

            // Same rule as the Outstanding Amounts screen.
            final pending = daily
                .where(isPendingDl)
                .fold(0.0, (a, x) => a + x.balance);

            final items = <(String, String, VoidCallback?)>[
              // முதலீட்டுத் தொகை: keyed in by the user (edit icon at the end)
              (S.investmentAmount, money.format(capital),
                  () => _editCapital(capital)),
              // சுழற்சி தொகை (formerly மொத்த தொகை)
              (S.circulatingAmount, money.format(total), null),
              // கையிருப்பு தொகை = முதலீட்டுத் தொகை - சுழற்சி தொகை
              (S.holdingAmount, money.format(capital - total), null),
              (S.pendingAmount, money.format(pending), null),
              (S.profit,
                  money.format(
                      dSum((x) => x.interest) + mSum((x) => x.collected)),
                  null),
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
                    _DashItem(items[i].$1, items[i].$2, onEdit: items[i].$3),
                    if (i < items.length - 1)
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: Colors.green.shade100,
                      ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// One line: label on the left, amount on the right.
/// [onEdit] shows a small edit icon at the end of the line.
class _DashItem extends StatelessWidget {
  final String label, value;
  final VoidCallback? onEdit;
  const _DashItem(this.label, this.value, {this.onEdit});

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
            // fixed gutter so all amounts stay right-aligned
            SizedBox(
              width: 30,
              height: 20,
              child: onEdit == null
                  ? null
                  : InkResponse(
                      onTap: onEdit,
                      radius: 16,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Icon(Icons.edit,
                            size: 18, color: Colors.green.shade700),
                      ),
                    ),
            ),
          ],
        ),
      );
}

/// Divider with italic text in the middle.
class _SectionDivider extends StatelessWidget {
  final String text;
  final double fontSize;
  const _SectionDivider(this.text, {this.fontSize = 16});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const Expanded(child: Divider(thickness: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              text,
              style: TextStyle(
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
                fontSize: fontSize,
                color: Colors.black,
              ),
            ),
          ),
          const Expanded(child: Divider(thickness: 1)),
        ],
      );
}

class _MenuButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _MenuButton(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        elevation: 2,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                Icon(icon, size: 28, color: Colors.green.shade700),
                const SizedBox(height: 6),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ),
      );
}