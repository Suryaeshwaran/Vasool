import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../calc.dart';
import '../data/repo.dart';
import '../models/debtor.dart';
import '../strings.dart';
import 'home_screen.dart' show money;

class AddScreen extends StatefulWidget {
  /// null = add a new debtor; otherwise edit this debtor.
  final Debtor? editing;
  const AddScreen({super.key, this.editing});

  @override
  State<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends State<AddScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _surety = TextEditingController(); // ஜாமீன்
  final _amount = TextEditingController();
  final _brokerage = TextEditingController();
  final _note = TextEditingController(); // குறிப்பு
  DateTime? _start;
  bool _saving = false;
  bool _offline = false; // true when server is unreachable
  final _fmt = DateFormat('dd-MM-yyyy');

  static String _num(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

  @override
  void initState() {
    super.initState();
    final d = widget.editing;
    if (d != null) {
      _name.text = d.name;
      _surety.text = d.surety;
      _amount.text = _num(d.principal);
      _brokerage.text = d.brokerage == 0 ? '' : _num(d.brokerage);
      _start = d.start;
      _note.text = d.note;
    }
    // For new records only: probe the server so the user knows right away
    // whether adding will work before they fill in the whole form.
    if (d == null) _checkConnectivity();
  }

  /// Quick server probe: try to fetch the counter doc.
  /// Sets _offline = true if the server is unreachable.
  Future<void> _checkConnectivity() async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(Repo.i.uid)
          .collection('meta')
          .doc('counter')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
      if (mounted) setState(() => _offline = false);
    } catch (_) {
      if (mounted) setState(() => _offline = true);
    }
  }

  /// Returns true if the exception means "no internet" rather than
  /// some other Firestore or logic error.
  static bool _isOfflineError(Object e) {
    if (e is TimeoutException) return true;
    if (e is FirebaseException) {
      return e.code == 'unavailable' ||
          e.code == 'deadline-exceeded' ||
          e.code == 'failed-precondition';
    }
    return false;
  }

  @override
  void dispose() {
    _name.dispose();
    _surety.dispose();
    _amount.dispose();
    _brokerage.dispose();
    _note.dispose();
    super.dispose();
  }

  double get _p => double.tryParse(_amount.text) ?? 0;
  double get _b => double.tryParse(_brokerage.text) ?? 0;

  /// முடிவு தேதி is calculated automatically from the start date.
  DateTime? get _end => _start == null ? null : Calc.endDate(_start!);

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
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Select start date')));
      return;
    }
    final editing = widget.editing;
    if (editing != null) {
      // payments outside the new date range will be removed -> ask first
      final out =
          await Repo.i.countPaymentsOutside(editing.id, _start!, _end!);
      if (!mounted) return;
      if (out > 0) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.warning_amber_rounded,
                color: Colors.red, size: 36),
            title: const Text('Payments will be deleted'),
            content: Text(
                '$out payment entr${out == 1 ? 'y falls' : 'ies fall'} outside '
                'the new dates (the start date itself is not counted) and will '
                'be permanently deleted. This cannot be undone.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Yes, Update'),
              ),
            ],
          ),
        );
        if (ok != true) return;
      }
      setState(() => _saving = true);
      // Edits work offline (plain batch write, no counter read needed).
      await Repo.i.update(
          id: editing.id,
          name: _name.text.trim(),
          surety: _surety.text.trim(),
          principal: _p,
          brokerage: _b,
          start: _start!,
          end: _end!,
          note: _note.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated  ID ${editing.id}')));
      Navigator.pop(context);
      return;
    }
    // --- New record: requires server for the counter transaction ---
    setState(() => _saving = true);
    try {
      final id = await Repo.i.add(
          name: _name.text.trim(),
          surety: _surety.text.trim(),
          principal: _p,
          brokerage: _b,
          start: _start!,
          end: _end!,
          note: _note.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Saved  ID $id')));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (_isOfflineError(e)) _offline = true;
      });
      final msg = _isOfflineError(e)
          ? 'Internet needed to add a new person'
          : 'Could not save: $e';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 4),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.editing == null
              ? 'Add New'
              : 'Edit  ID ${widget.editing!.id}')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Show an offline warning banner only on the Add New screen
                // (editing works offline, so no banner needed there).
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
                            'No internet connection — adding a new person requires internet.',
                            style: TextStyle(
                                color: Colors.orange.shade800, fontSize: 13),
                          ),
                        ),
                        IconButton(
                          icon:
                              Icon(Icons.refresh, color: Colors.orange.shade700),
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
                  onChanged: (_) => setState(() {}),
                  validator: (v) =>
                      (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _brokerage,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                  ],
                  decoration: const InputDecoration(
                      labelText: S.brokerage, border: OutlineInputBorder()),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: _DateBox(
                          S.startDate,
                          _start == null ? '' : _fmt.format(_start!),
                          _pickStart)),
                  const SizedBox(width: 12),
                  // முடிவு தேதி: auto-calculated, not editable
                  Expanded(
                      child: _DateBox(
                          S.endDate,
                          _end == null ? '' : _fmt.format(_end!),
                          null)),
                ]),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                      labelText: S.note,
                      alignLabelWithHint: true,
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      _row(S.received,
                          money.format(widget.editing?.received ?? 0)),
                      _row(
                          S.pendingAmount,
                          money.format(Calc.balance(
                              _p, widget.editing?.received ?? 0))),    
                      _row(S.threeMonthInterest,
                          money.format(Calc.interest(_p))),
                      _row(S.brokerage, money.format(_b)),        
                    ]),
                  ),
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

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(a), Text(b, style: const TextStyle(fontWeight: FontWeight.bold))],
        ),
      );
}

class _DateBox extends StatelessWidget {
  final String label, value;
  final VoidCallback? onTap; // null = read-only (auto-calculated)
  const _DateBox(this.label, this.value, this.onTap);

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
              labelText: label,
              border: const OutlineInputBorder(),
              filled: onTap == null,
              fillColor: onTap == null ? Colors.green.shade50 : null,
              suffixIcon: Icon(
                  onTap == null ? Icons.event_available : Icons.calendar_today,
                  size: 18)),
          child: Text(value.isEmpty ? ' ' : value),
        ),
      );
}