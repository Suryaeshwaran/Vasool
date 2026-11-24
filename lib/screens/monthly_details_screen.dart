import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../data/monthly_repo.dart';
import '../models/monthly_loan.dart';
import '../strings.dart';
import 'add_monthly_screen.dart';
import 'home_screen.dart' show money;

/// Details of one Monthly entry + its payment list.
/// Used full-screen on phones and as the right pane on tablets.
class MonthlyDetailsView extends StatelessWidget {
  final int loanId;
  final VoidCallback? onDeleted; // called after the entry is deleted
  const MonthlyDetailsView({super.key, required this.loanId, this.onDeleted});

  static final _fmt = DateFormat('dd-MM-yyyy');
  static String _num(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MonthlyLoan?>(
      stream: MonthlyRepo.i.loan(loanId),
      builder: (context, ls) {
        if (ls.hasError) return Center(child: Text('${ls.error}'));
        final l = ls.data;
        if (l == null) return const Center(child: CircularProgressIndicator());
        return StreamBuilder<List<MonthlyPayment>>(
          stream: MonthlyRepo.i.payments(loanId),
          builder: (context, ps) {
            final pays = ps.data ?? const <MonthlyPayment>[];
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ---- Edit / Delete ----
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    children: [
                      TextButton.icon(
                        icon: Icon(Icons.edit, color: Colors.green.shade700),
                        label: Text('Edit',
                            style: TextStyle(color: Colors.green.shade700)),
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    AddMonthlyScreen(editing: l))),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        label: const Text('Delete',
                            style: TextStyle(color: Colors.red)),
                        onPressed: () => _confirmDelete(context, l),
                      ),
                    ],
                  ),
                ),
                // ---- Part 1: person details ----
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      _kv(S.loanNo, '${l.id}'),
                      _kv(S.name, l.name),
                      _kv(S.surety, l.surety),
                      _kv(S.startDate, _fmt.format(l.start)),
                      _kv(S.totalAmount, money.format(l.principal)),
                      // rate shown with the label, e.g. மாத வட்டி (2 %)
                      _kv('${S.monthlyInterest} (${l.rate} %)', money.format(l.interest)),
                      _kv(S.balance, money.format(l.balance)),
                      _kv(S.totalInterest, money.format(l.collected)),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                // ---- Finish amount (closes the principal) ----
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.orange.shade800,
                      padding: const EdgeInsets.symmetric(vertical: 14)),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text(S.finishAmount),
                  onPressed:
                      l.balance <= 0 ? null : () => _confirmFinish(context, l),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      padding: const EdgeInsets.symmetric(vertical: 14)),
                  icon: const Icon(Icons.add_card),
                  label: const Text(S.monthlyInterest),
                  onPressed: () => _record(context, l, pays),
                ),
                const SizedBox(height: 16),
                // ---- Part 2: payments made ----
                const Text('Payments',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (pays.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: Text('No payments yet')),
                  )
                else
                  Table(
                    border: TableBorder.all(color: Colors.grey.shade400),
                    defaultVerticalAlignment:
                        TableCellVerticalAlignment.middle,
                    columnWidths: const {
                      0: FlexColumnWidth(1.2),
                      1: FlexColumnWidth(1),
                      2: FixedColumnWidth(52),
                    },
                    children: [
                      _row(const [S.date, S.interest, ''], header: true),
                      for (final p in pays)
                        _row([_fmt.format(p.date), money.format(p.amount), ''],
                            onDelete: () => _confirmDeletePayment(context, l, p)),
                    ],
                  ),
              ],
            );
          },
        );
      },
    );
  }

  static Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k),
            Text(v, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      );

  /// Header cells are centred (white text on dark green); data cells keep
  /// their alignment (date left, amount right).
  static TableRow _row(List<String> c,
      {bool header = false, VoidCallback? onDelete}) {
        Widget cell(String t, {bool right = false, bool center = false}) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              child: Text(
                t,
                textAlign: (header || center)
                    ? TextAlign.center
                    : (right ? TextAlign.right : TextAlign.left),
                style: TextStyle(
                  fontWeight: header ? FontWeight.bold : null,
                  color: header ? Colors.white : null,
                ),
              ),
            );
    return TableRow(
      decoration:
          BoxDecoration(color: header ? Colors.green.shade900 : null),
      children: [
        cell(c[0], center: true),
        cell(c[1], right: true),
        header
            ? const SizedBox.shrink()
            : IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                iconSize: 20,
                tooltip: 'Delete payment',
                onPressed: onDelete,
              ),
      ],
    );
  }

  static bool _isOfflineError(Object e) {
    if (e is TimeoutException) return true;
    if (e is FirebaseException) {
      return e.code == 'unavailable' ||
          e.code == 'deadline-exceeded' ||
          e.code == 'failed-precondition';
    }
    return false;
  }

  Future<void> _run(BuildContext context, Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (context.mounted) {
        final msg = _isOfflineError(e)
            ? 'Internet needed to record a payment'
            : 'Failed: $e';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  /// Finish Amount: confirm, then set balance to 0 (total amount is kept).
  Future<void> _confirmFinish(BuildContext context, MonthlyLoan l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.finishAmount),
        content: const Text(S.monthlyClosure),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, () => MonthlyRepo.i.finishAmount(l.id));
  }

  /// Record Payment: date and வட்டி (default = மாத வட்டி). Both editable.
  /// Date picker opens on the start date for the first payment; after that
  /// on the last payment date + 1 month.
  Future<void> _record(
      BuildContext context, MonthlyLoan l, List<MonthlyPayment> pays) async {
    var date = pays.isEmpty ? l.start : addOneMonth(pays.last.date);
    final amt = TextEditingController(text: _num(l.interest));
    String? err;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Record Payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setD(() => date = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                      labelText: S.date,
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.calendar_today, size: 18)),
                  child: Text(_fmt.format(date)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amt,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                ],
                decoration: InputDecoration(
                    labelText: S.interest,
                    errorText: err,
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
                if ((double.tryParse(amt.text) ?? 0) <= 0) {
                  setD(() => err = 'Enter amount');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final v = double.parse(amt.text);
    await _run(context, () => MonthlyRepo.i.addPayment(l.id, date, v));
  }

  Future<void> _confirmDeletePayment(
      BuildContext context, MonthlyLoan l, MonthlyPayment p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded,
            color: Colors.red, size: 36),
        title: const Text('Delete this payment?'),
        content: Text('${_fmt.format(p.date)}  -  ${money.format(p.amount)}\n\n'
            'It will be removed and ${S.totalInterest} will be reduced. '
            'This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, () => MonthlyRepo.i.deletePayment(l.id, p.id));
  }

  Future<void> _confirmDelete(BuildContext context, MonthlyLoan l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded,
            color: Colors.red, size: 36),
        title: Text('Delete ${l.name}?'),
        content: const Text(
            'WARNING: this person and ALL their payment entries will be '
            'permanently deleted. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, () async {
      await MonthlyRepo.i.delete(l.id);
      onDeleted?.call();
    });
  }
}