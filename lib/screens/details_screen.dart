import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../calc.dart';
import '../data/repo.dart';
import '../models/debtor.dart';
import '../strings.dart';
import 'add_screen.dart';
import 'home_screen.dart' show money;

/// Details of one debtor + the date-wise table. Used full-screen on phones
/// and as the right pane on tablets.
class DetailsView extends StatelessWidget {
  final int debtorId;
  final VoidCallback? onDeleted; // called after the debtor is deleted
  const DetailsView({super.key, required this.debtorId, this.onDeleted});

  static final _fmt = DateFormat('dd-MM-yyyy');
  static const _sundayBg = Color(0xFFD9F2D9); // light green

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Debtor?>(
      stream: Repo.i.debtor(debtorId),
      builder: (context, ds) {
        final d = ds.data;
        if (d == null) return const Center(child: CircularProgressIndicator());
        return StreamBuilder<Map<String, double>>(
          stream: Repo.i.payments(debtorId),
          builder: (context, ps) {
            final pay = ps.data ?? const <String, double>{};
            final days = <DateTime>[];
            // the start date itself is skipped: table begins the next day
            for (var x = DateTime(d.start.year, d.start.month, d.start.day + 1);
                !x.isAfter(d.end);
                x = DateTime(x.year, x.month, x.day + 1)) {
              days.add(x);
            }
            var cum = 0.0;
            final rows = <TableRow>[
              _row(const [S.date, S.credit, S.due], header: true),
            ];
            for (var i = 0; i < days.length; i++) {
              final day = days[i];
              final amt = pay[Repo.dayKey(day)] ?? 0;
              cum += amt;
              final bal = Calc.balance(d.principal, cum);
              final bg = day.weekday == DateTime.sunday ? _sundayBg : null;
              rows.add(_row([
                _fmt.format(day),
                amt == 0 ? '' : money.format(amt),
                money.format(bal),
              ], bg: bg, onEdit: () => _edit(context, d.id, day, amt)));
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton.icon(
                        icon: Icon(Icons.edit, color: Colors.green.shade700),
                        label: Text('Edit',
                            style: TextStyle(color: Colors.green.shade700)),
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => AddScreen(editing: d))),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        label: const Text('Delete',
                            style: TextStyle(color: Colors.red)),
                        onPressed: () => _confirmDelete(context, d),
                      ),
                    ],
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      _kv(S.loanNo, d.id.toString()),
                      _kv(S.name, d.name),
                      _kv(S.surety, d.surety),
                      _kv(S.totalAmount, money.format(d.principal)),
                      _kv(S.threeMonthInterest, money.format(d.interest)),
                      _kv(S.received, money.format(d.received)),
                      _kv(S.pendingAmount, money.format(d.balance)),
                      _kv(S.brokerage, money.format(d.brokerage)),
                      _kv(S.startDate, _fmt.format(d.start)),
                      _kv(S.endDate, _fmt.format(d.end)),
                      // குறிப்பு: shown only when something is saved,
                      // separated from the data above by a divider line
                      if (d.note.trim().isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Divider(height: 1, thickness: 3),
                        ),
                        _kvLong(S.note, d.note),
                      ],
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Table(
                  border: TableBorder.all(color: Colors.grey.shade400),
                  // header may wrap to two lines: keep cells vertically centred
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  columnWidths: const {
                    0: FlexColumnWidth(1.2), // Date
                    1: FlexColumnWidth(1), // Credit
                    2: FlexColumnWidth(1), // Due
                  },
                  children: rows,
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

  /// Like _kv, but the value can be long and wrap onto several lines.
  static Widget _kvLong(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k),
            const SizedBox(width: 16),
            Expanded(
              child: Text(v,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

  /// Header cells are all centred (white text on dark green); the date
  /// column is centred too. Amount cells keep their alignment (right).
  static TableRow _row(List<String> c,
      {bool header = false, Color? bg, VoidCallback? onEdit}) {
    Widget cell(String t,
        {bool right = false, bool center = false, VoidCallback? tap}) {
      final w = Padding(
        padding: EdgeInsets.symmetric(horizontal: header ? 6 : 10, vertical: 12),
        child: Text(
          t,
          // data cells never wrap (keeps dates on one line);
          // header cells may still wrap to two lines
          softWrap: header,
          overflow: header ? TextOverflow.clip : TextOverflow.fade,
          textAlign: (header || center)
              ? TextAlign.center
              : (right ? TextAlign.right : TextAlign.left),
          style: TextStyle(
            fontWeight: header ? FontWeight.bold : null,
            color: header ? Colors.white : null,
          ),
        ),
      );
      return tap == null ? w : InkWell(onTap: tap, child: w);
    }

    return TableRow(
      decoration: BoxDecoration(color: header ? Colors.green.shade900 : bg),
      children: [
        cell(c[0], center: true),
        cell(c[1], right: true, tap: header ? null : onEdit),
        cell(c[2], right: true),
      ],
    );
  }

  Future<void> _edit(
      BuildContext context, int id, DateTime day, double current) async {
    final ctl = TextEditingController(
        text: current == 0 ? '' : current.toStringAsFixed(current % 1 == 0 ? 0 : 2));
    final v = await showDialog<double>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${S.credit}  ${_fmt.format(day)}'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, double.tryParse(ctl.text) ?? 0),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (v != null) {
      try {
        await Repo.i.setPayment(id, day, v);
      } on TimeoutException {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Internet needed to record a payment'),
          duration: Duration(seconds: 4),
        ));
      } on FirebaseException catch (e) {
        if (!context.mounted) return;
        final msg = (e.code == 'unavailable' ||
                e.code == 'deadline-exceeded' ||
                e.code == 'failed-precondition')
            ? 'Internet needed to record a payment'
            : 'Could not save: ${e.message ?? e.code}';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg),
          duration: const Duration(seconds: 4),
        ));
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not save: $e'),
          duration: const Duration(seconds: 4),
        ));
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context, Debtor d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded,
            color: Colors.red, size: 36),
        title: Text('Delete ${d.id} - ${d.name}?'),
        content: const Text(
            'This person and ALL their payment entries will be permanently '
            'deleted. This cannot be undone.'),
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
    if (ok != true) return;
    await Repo.i.delete(d.id);
    onDeleted?.call();
  }
}