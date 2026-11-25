import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/repo.dart';

/// Edit the last-used ID counters. The next new entry gets value + 1.
class ResetCounterScreen extends StatefulWidget {
  const ResetCounterScreen({super.key});

  @override
  State<ResetCounterScreen> createState() => _ResetCounterScreenState();
}

class _ResetCounterScreenState extends State<ResetCounterScreen> {
  final _daily = TextEditingController();
  final _monthly = TextEditingController();
  bool _loaded = false, _saving = false;
  bool _offline = false; // true when server is unreachable
  int _origD = 0, _origM = 0; // values loaded from the DB

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Probes the server first; if reachable, loads the counters.
  /// If not, shows the offline banner and keeps Save disabled.
  Future<void> _load() async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(Repo.i.uid)
          .collection('meta')
          .doc('counter')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      if (mounted) setState(() => _offline = true);
      return;
    }
    if (mounted) setState(() => _offline = false);
    try {
      final v = await Repo.i.loadCounters();
      if (!mounted) return;
      setState(() {
        _origD = v[0];
        _origM = v[1];
        _daily.text = '${v[0]}';
        _monthly.text = '${v[1]}';
        _loaded = true;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Load failed: $e')));
    }
  }

  @override
  void dispose() {
    _daily.dispose();
    _monthly.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final d = int.tryParse(_daily.text.trim());
    final m = int.tryParse(_monthly.text.trim());
    if (d == null || m == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter valid numbers')));
      return;
    }
    final changeD = d != _origD, changeM = m != _origM;
    if (!changeD && !changeM) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No changes')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset counter?'),
        content: Text([
          if (changeD) 'Next Daily-DL ID will be ${d + 1}',
          if (changeM) 'Next Monthly ID will be ${m + 1}',
        ].join('\n')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reset')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = true);
    try {
      await Repo.i
          .setCounters(
              daily: changeD ? d : null, monthly: changeM ? m : null)
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Saved')));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Save failed: $e')));
    }
  }

  Widget _field(String label, TextEditingController c) => TextField(
        controller: c,
        enabled: _loaded && !_saving,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
            labelText: label, border: const OutlineInputBorder()),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Counter')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_offline)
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
                          'No internet connection - Refresh Needs to be Online',
                          style: TextStyle(
                              color: Colors.orange.shade800, fontSize: 13),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.refresh,
                            color: Colors.orange.shade700),
                        iconSize: 20,
                        tooltip: 'Retry',
                        onPressed: _load,
                      ),
                    ],
                  ),
                ),
              _field('Daily-DL (last ID)', _daily),
              const SizedBox(height: 16),
              _field('Monthly (last ID)', _monthly),
              const SizedBox(height: 8),
              const Text('Next new entry gets last ID + 1.',
                  style: TextStyle(color: Colors.black54, fontSize: 12)),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: (_loaded && !_saving && !_offline) ? _save : null,
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}