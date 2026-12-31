import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'main.dart';
import 'results.dart';
import 'style.dart';

enum Order {
  az('A to Z'),
  most('Most used'),
  least('Least used');

  const Order(this.label);
  final String label;
}

class Glossary extends StatefulWidget {
  const Glossary({super.key});

  @override
  State<Glossary> createState() => _GlossaryState();
}

class _GlossaryState extends State<Glossary> {
  static final all = [
    for (final w in engine.words)
      if (w.word.startsWith(RegExp('[a-z]'))) w,
  ]..sort((a, b) => a.word.compareTo(b.word));

  String filter = '', letter = '';
  Order order = Order.az;
  bool notes = false, names = false;
  late List<Word> list = pick();
  final scroll = ScrollController();

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  List<Word> pick() {
    final found = [
      for (final w in all)
        if (w.word.startsWith(letter) &&
            w.word.contains(filter) &&
            (!notes || engine.notes.containsKey(w.word)) &&
            (names || !w.name))
          w,
    ];
    if (order != Order.az) {
      final way = order == Order.most ? -1 : 1;
      found.sort(
        (a, b) => a.count != b.count
            ? way * (a.count - b.count)
            : a.word.compareTo(b.word),
      );
    }
    return found;
  }

  void change(VoidCallback what) {
    setState(() {
      what();
      list = pick();
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: const Text('Glossary', style: title),
              ),
              const SizedBox(height: 14),
              TextField(
                onChanged: (t) => change(() => filter = normal(t.trim())),
                autocorrect: false,
                style: body,
                decoration: box('Filter words'),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Row(
            spacing: 8,
            children: [
              PopupMenuButton(
                tooltip: 'Order',
                color: field,
                onSelected: (o) => change(() => order = o),
                itemBuilder: (_) => [
                  for (final o in Order.values)
                    PopupMenuItem(
                      value: o,
                      child: Text(o.label, style: soft),
                    ),
                ],
                child: Chip(
                  label: Text(order.label),
                  avatar: const Icon(Icons.sort, color: gold),
                ),
              ),
              FilterChip(
                label: const Text('Only Austen-era notes'),
                selected: notes,
                onSelected: (v) => change(() => notes = v),
              ),
              FilterChip(
                label: const Text('Include names'),
                selected: names,
                onSelected: (v) => change(() => names = v),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final l in 'abcdefghijklmnopqrstuvwxyz'.split(''))
                Semantics(
                  selected: letter == l,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      shape: const CircleBorder(),
                      backgroundColor: letter == l ? rust : null,
                      foregroundColor: letter == l ? ink : softInk,
                    ),
                    onPressed: () =>
                        change(() => letter = letter == l ? '' : l),
                    child: Text(
                      l.toUpperCase(),
                      semanticsLabel: 'Words starting with ${l.toUpperCase()}',
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: Text(count(list.length, 'word'), style: soft),
        ),
        const Divider(),
        Expanded(
          child: ListView.separated(
            controller: scroll,
            itemCount: list.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (context, i) => WordTile(
              list[i].word,
              trailing: Text(count(list[i].count, 'time'), style: soft),
            ),
          ),
        ),
      ],
    ),
  );
}

class WordTile extends StatelessWidget {
  const WordTile(this.word, {super.key, required this.trailing});
  final String word;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final brief = engine.brief(word);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      onTap: () => look(context, word),
      title: Text(word, style: body.copyWith(fontSize: 20)),
      subtitle: brief.isEmpty ? null : Text(brief, style: soft),
      trailing: trailing,
    );
  }
}
