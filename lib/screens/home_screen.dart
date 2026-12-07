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

  /// Once per day: list the Monthly people who missed their due date.
  Future<void> _checkOverdue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      if (prefs.getString(_kOverdueShownOn) == today) return;

      final loans = await MonthlyRepo.i.loans().first;
      final list = Calc.monthlyOverdueList(loans);
      if (list.isEmpty || !mounted) return;

      // remember only when the popup is really shown
      await prefs.setString(_kOverdueShownOn, today);
      if (!mounted) return;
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

/// Weekly Profit: DL customers whose start date is within 117 days.
/// Total = sum of their weekly amounts (6% of total amount),
/// Paid = payments dated Mon-Sun of this week (saved from the details screen),
/// Due = Total - Paid.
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
          final eligible = s.data!.where((d) => Calc.inWeeklyWindow(d)).toList();
          final total =
              eligible.fold(0.0, (a, d) => a + Calc.weeklyAmount(d.principal));
          return _WeeklyTable(
            ids: [for (final d in eligible) d.id],
            total: total,
            from: Calc.weekStart(),
            to: Calc.weekEnd(),
          );
        },
      );
}

class _WeeklyTable extends StatefulWidget {
  final List<int> ids;
  final double total;
  final DateTime from, to;
  const _WeeklyTable(
      {required this.ids,
      required this.total,
      required this.from,
      required this.to});

  @override
  State<_WeeklyTable> createState() => _WeeklyTableState();
}

class _WeeklyTableState extends State<_WeeklyTable> {
  late String _key = _keyOf(widget);
  late Stream<double> _paid =
      Repo.i.paidBetween(widget.ids, widget.from, widget.to);

  static String _keyOf(_WeeklyTable w) =>
      '${w.ids.join(",")}|${Repo.dayKey(w.from)}';

  @override
  void didUpdateWidget(covariant _WeeklyTable old) {
    super.didUpdateWidget(old);
    // re-subscribe only when the customer set or the week changes
    final k = _keyOf(widget);
    if (k != _key) {
      _key = k;
      _paid = Repo.i.paidBetween(widget.ids, widget.from, widget.to);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<double>(
        stream: _paid,
        builder: (context, snap) {
          final paid = snap.data;
          final due = paid == null ? null : widget.total - paid;
          return Column(children: [
            _row(const [S.total, S.credit, S.due], header: true),
            _row([
              money.format(widget.total),
              paid == null ? '...' : money.format(paid),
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