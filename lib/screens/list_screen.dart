import 'package:flutter/material.dart';
import '../data/repo.dart';
import '../models/debtor.dart';
import '../strings.dart';
import 'details_screen.dart';
import 'home_screen.dart' show money;

class ListScreen extends StatefulWidget {
  const ListScreen({super.key});

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  int? _selected; // used on tablets (master-detail)
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.list)),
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
                                    '${d.id}  ${s.data?.name ?? d.name}'),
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
          SizedBox(width: 380, child: listPane),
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

class _ListPane extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: TextField(
          onChanged: onQuery,
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search name / ID',
              border: OutlineInputBorder(),
              isDense: true),
        ),
      ),
      Container(
        color: Colors.green.shade50,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: const Row(children: [
          SizedBox(width: 50, child: Text('ID', style: _h)),
          Expanded(child: Text(S.name, style: _h)),
          SizedBox(width: 90, child: Text(S.total, style: _h, textAlign: TextAlign.right)),
          SizedBox(width: 90, child: Text(S.due, style: _h, textAlign: TextAlign.right)),
        ]),
      ),
      Expanded(
        child: StreamBuilder<List<Debtor>>(
          stream: Repo.i.debtors(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final q = query.toLowerCase();
            final items = snap.data!
                .where((d) =>
                    q.isEmpty ||
                    d.name.toLowerCase().contains(q) ||
                    '${d.id}'.contains(q))
                .toList();
            return ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final d = items[i];
                // பாக்கி is 0 -> fully paid: grey, like a disabled row
                final paid = d.balance <= 0;
                final grey = Colors.grey.shade600;
                final dim = paid ? TextStyle(color: grey) : null;
                return ListTile(
                  selected: d.id == selected,
                  selectedTileColor: Colors.green.shade50,
                  tileColor: paid ? Colors.grey.shade300 : null,
                  onTap: () => onTap(d),
                  title: Row(children: [
                    SizedBox(width: 50, child: Text('${d.id}', style: dim)),
                    Expanded(
                        child: Text(d.name,
                            overflow: TextOverflow.ellipsis, style: dim)),
                    SizedBox(
                        width: 90,
                        child: Text(money.format(d.principal),
                            textAlign: TextAlign.right, style: dim)),
                    SizedBox(
                        width: 90,
                        child: Text(money.format(d.balance),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: paid ? grey : Colors.red.shade700))),
                  ]),
                );
              },
            );
          },
        ),
      ),
    ]);
  }
}

const _h = TextStyle(fontWeight: FontWeight.bold);