import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../calc.dart';
import '../data/monthly_repo.dart';
import '../data/repo.dart';
import '../models/monthly_loan.dart';
import '../strings.dart';
import 'home_screen.dart' show money;

/// Add New (Monthly): பெயர், மொத்த தொகை, ஆரம்ப தேதி -> மாத வட்டி = P x 3%
class AddMonthlyScreen extends StatefulWidget {
  /// null = add a new entry; otherwise edit this entry.
  final MonthlyLoan? editing;
  const AddMonthlyScreen({super.key, this.editing});

  @override
  State<AddMonthlyScreen> createState() => _AddMonthlyScreenState();
}

class _AddMonthlyScreenState extends State<AddMonthlyScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _surety = TextEditingController(); // ஜாமீன்
  final _amount = TextEditingController();
  final _balance = TextEditingController(); // நிலுவை தொகை
  DateTime? _start;
  int _rate = Calc.defaultMonthlyRate; // வட்டி % : 3 / 4 / 5 / 6
  bool _saving = false;
  bool _offline = false;
  final _fmt = DateFormat('dd-MM-yyyy');

  double get _p => double.tryParse(_amount.text) ?? 0;
  double get _b => double.tryParse(_balance.text) ?? 0;

  static String _num(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _name.text = e.name;
      _surety.text = e.surety;
      _amount.text = _num(e.principal);
      _balance.text = _num(e.balance);
      _start = e.start;
      _rate = Calc.monthlyRates.contains(e.rate)
          ? e.rate
          : Calc.defaultMonthlyRate;
    }
    if (e == null) _checkConnectivity();
  }

  @override
  void dispose() {
    _name.dispose();
    _surety.dispose();
    _amount.dispose();
    _balance.dispose();
    super.dispose();
  }

  Future<void> _checkConnectivity() async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(Repo.i.uid)
          .collection('meta')
          .doc('monthlyCounter')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
      if (mounted) setState(() => _offline = false);
    } catch (_) {
      if (mounted) setState(() => _offline = true);
    }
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

  Future<void> _pickStart() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _start ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _start = d);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_start == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Select start date')));
      return;
    }
    setState(() => _saving = true);
    final editing = widget.editing;
    if (editing != null) {
      // Edits work offline — no counter read needed.
      try {
        await MonthlyRepo.i.update(
            id: editing.id,
            name: _name.text.trim(),
            surety: _surety.text.trim(),
            principal: _p,
            start: _start!,
            rate: _rate,
            balance: _b);
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Updated')));
        Navigator.pop(context);
      } catch (e) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not save: $e'),
          duration: const Duration(seconds: 4),
        ));
      }
      return;
    }
    // --- New record: requires server for the counter transaction ---
    // (balance is saved equal to the total amount inside MonthlyRepo.add)
    try {
      await MonthlyRepo.i
          .add(
              name: _name.text.trim(),
              surety: _surety.text.trim(),
              principal: _p,
              start: _start!,
              rate: _rate)
          .timeout(const Duration(seconds: 8));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Saved')));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (_isOfflineError(e)) _offline = true;
      });
      final msg = _isOfflineError(e)
          ? 'Internet needed to add a new monthly entry'
          : 'Could not save: $e';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 4),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.editing == null;
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.editing == null
              ? 'Add New (Monthly)'
              : 'Edit (Monthly)')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (widget.editing == null && _offline)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      border: Border.all(color: Colors.orange.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.wifi_off,
                            color: Colors.orange.shade700, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'No internet connection — adding a new entry requires internet.',
                            style: TextStyle(
                                color: Colors.orange.shade800, fontSize: 13),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.refresh,
                              color: Colors.orange.shade700),
                          iconSize: 20,
                          tooltip: 'Retry',
                          onPressed: _checkConnectivity,
                        ),
                      ],
                    ),
                  ),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                      labelText: S.name, border: OutlineInputBorder()),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _surety,
                  decoration: const InputDecoration(
                      labelText: S.surety, border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                  ],
                  decoration: const InputDecoration(
                      labelText: S.totalAmount, border: OutlineInputBorder()),
                  onChanged: (_) => setState(() {
                    // new entry: balance simply follows the total amount
                    if (isNew) _balance.text = _amount.text;
                  }),
                  validator: (v) =>
                      (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: InkWell(
                        onTap: _pickStart,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                              labelText: S.startDate,
                              border: OutlineInputBorder(),
                              suffixIcon:
                                  Icon(Icons.calendar_today, size: 18)),
                          child: Text(
                              _start == null ? ' ' : _fmt.format(_start!)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // வட்டி combo: 3 / 4 / 5 / 6 %
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<int>(
                        initialValue: _rate,
                        decoration: const InputDecoration(
                            labelText: S.interest,
                            border: OutlineInputBorder()),
                        items: [
                          for (final r in Calc.monthlyRates)
                            DropdownMenuItem(value: r, child: Text('$r %')),
                        ],
                        onChanged: (v) =>
                            setState(() => _rate = v ?? _rate),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${S.monthlyInterest} ($_rate %)'),
                        Text(money.format(Calc.monthlyInterest(_p, _rate)),
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // நிலுவை தொகை: read-only (= total amount) when adding,
                // editable when editing.
                TextFormField(
                  controller: _balance,
                  readOnly: isNew,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                  ],
                  decoration: InputDecoration(
                      labelText: S.balance,
                      border: const OutlineInputBorder(),
                      filled: isNew),
                  validator: (v) =>
                      double.tryParse(v ?? '') == null ? 'Required' : null,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: _saving ? null : _save,
                  child: const Text('Save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}