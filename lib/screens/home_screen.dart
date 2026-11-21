import 'package:flutter/material.dart';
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
          // ---------------- Hero banner (tap to edit) ----------------
          const _HeroBanner(),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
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
                        child: Text(
                            _showStats ? 'Hide Profits' : 'Show Profits',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600)),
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

/// Banner below the app bar: same colour as the app bar, curved bottom edge.
/// Text + font size are stored at users/{uid}/meta/company; tap to edit.
class _HeroBanner extends StatefulWidget {
  const _HeroBanner();

  @override
  State<_HeroBanner> createState() => _HeroBannerState();
}

class _HeroBannerState extends State<_HeroBanner> {
  late final Stream<({String name, double size})> _stream = Repo.i.company();

  // allowed font size range in the edit dialog
  static const double _minSize = 12;
  static const double _maxSize = 40;

  static String _sizeText(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

  Future<void> _edit(String name, double size) async {
    final nameCtl = TextEditingController(text: name);
    final sizeCtl = TextEditingController(text: _sizeText(size));
    String? nameErr, sizeErr;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Edit banner'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                    labelText: 'Text',
                    errorText: nameErr,
                    border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: sizeCtl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                ],
                decoration: InputDecoration(
                    labelText: 'Font size (${_sizeText(_minSize)}-'
                        '${_sizeText(_maxSize)})',
                    errorText: sizeErr,
                    border: const OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final n = nameCtl.text.trim();
                final s = double.tryParse(sizeCtl.text);
                setD(() {
                  nameErr = n.isEmpty ? 'Enter text' : null;
                  sizeErr = (s == null || s < _minSize || s > _maxSize)
                      ? 'Enter ${_sizeText(_minSize)} to ${_sizeText(_maxSize)}'
                      : null;
                });
                if (nameErr == null && sizeErr == null) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await Repo.i.setCompany(nameCtl.text.trim(), double.parse(sizeCtl.text));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Save failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<({String name, double size})>(
      stream: _stream,
      builder: (context, snap) {
        final c = snap.data;
        // green -> near-black gradient, so it differs from the flat app bar
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFF0F6E13), Color(0xFF04140A)],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            boxShadow: [
              BoxShadow(
                  color: Colors.black38, blurRadius: 8, offset: Offset(0, 3)),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(32)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: c == null ? null : () => _edit(c.name, c.size),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 72),
                alignment: Alignment.center,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Text(
                  c?.name ?? '',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: c?.size ?? Repo.defaultCompanySize,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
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

            final total =
                dSum((x) => x.balance) +
                mSum((x) => x.principal);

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
  const _SectionDivider(this.text);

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
                fontSize: 16,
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